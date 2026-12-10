# frozen_string_literal: true

class UsersController < WithUserController
  DEFAULT_PAGE_SIZE = 25
  MAX_PAGE_SIZE = 100

  # sort=<field> or sort=-<field>, keyed by the serializer's attribute names.
  # Names sort by the alias for an alias user: their real name would place them
  # among the people it belongs to. Blank names go last either way.
  SORTABLE_COLUMNS = {
    "given-name" => "LOWER(NULLIF(TRIM(CASE WHEN users.uses_alias THEN users.alias_first_name ELSE users.first_name END), ''))",
    "family-name" => "LOWER(NULLIF(TRIM(CASE WHEN users.uses_alias THEN users.alias_last_name ELSE users.last_name END), ''))",
    "uses-alias" => "users.uses_alias",
    "admin" => "users.admin"
  }.freeze
  UNKNOWN_SORT_ERROR = "sort must be one of: #{SORTABLE_COLUMNS.keys.join(", ")}"

  # The inherited subject authorization is per-user and meaningless for a
  # collection, so index swaps it for an admin gate. The enumeration guard is
  # unaffected: a non-admin gets no listing at all.
  skip_before_action :authorize_user!, only: :index
  before_action :require_admin!, only: :index

  def index
    scope = filtered_users
    total = scope.count

    render json: paginated(scope),
      include: params[:include],
      fields: field_params,
      meta: {
        total: total,
        page: page_number,
        size: page_size,
        pages: total.zero? ? 0 : (total.to_f / page_size).ceil
      },
      status: :ok
  end

  def show
    render json: @user, include: params[:include], fields: field_params
  end

  def destroy
    @user.destroy!
    render json: "", status: 204
  end

  def update
    refusal = demotion_refusal || alias_refusal
    return render json: {errors: [{detail: refusal}]}, status: :unprocessable_content if refusal

    @user.update!(user_params)
    @user.set_arbitrary_attributes!(data_attrs)

    render json: @user, status: :ok
  rescue ActiveRecord::RecordInvalid => e
    render json: {errors: formatted_errors("record_invalid", e)}, status: :unprocessable_content
  end

  protected

  def user_id_attribute
    :id
  end

  # Admins manage anyone; everyone else keeps the inherited self-only rule.
  def authorized_for_subject?
    current_user&.admin || super
  end

  private

  # JSON:API names mapped onto real columns. compact so an absent key leaves
  # the column alone rather than nulling it; false is kept, only nil dropped.
  def user_params
    permitted = data_attrs.permit(*update_keys)

    {
      email: permitted[:email],
      first_name: permitted[:"given-name"],
      last_name: permitted[:"family-name"],
      admin: permitted[:admin],
      uses_alias: permitted[:"uses-alias"],
      alias_first_name: permitted[:"alias-given-name"],
      alias_last_name: permitted[:"alias-family-name"]
    }.compact
  end

  # Only an admin may set admin: a non-admin can PATCH their own record, so
  # permitting it unconditionally would be a self-promotion path. Email likewise:
  # an invite is redeemed by matching it, so setting your own would let you claim
  # someone else's. The alias is the admins' to manage too.
  def update_keys
    keys = [:"given-name", :"family-name"]
    keys.push(:email, :admin, :"uses-alias", :"alias-given-name", :"alias-family-name") if current_user&.admin
    keys
  end

  # Dropping the last admin, or your own admin flag, locks everyone out of /users
  # and the grants endpoints (both behind require_admin!). The last-admin case is
  # checked first: only an admin can send admin, so the last admin is always the
  # caller and the self check would otherwise hide it. The flag is cast because a
  # form-encoded "false" must not slip past a strict == false.
  def demotion_refusal
    return unless @user.admin? && ActiveModel::Type::Boolean.new.cast(user_params[:admin]) == false

    if User.where(admin: true).where.not(id: @user.id).none?
      "The last remaining admin cannot be demoted."
    elsif @user.id == current_user.id
      "You cannot remove your own admin access."
    end
  end

  # An alias is one-way: turning it off would reveal the person to every admin.
  # Checked here rather than in the model so that it can still be undone from a
  # console, and so that a login or redemption is never blocked by a missing name.
  def alias_refusal
    changes = user_params.slice(:uses_alias, :alias_first_name, :alias_last_name)
    return if changes.empty?

    result = @user.dup.tap { |user| user.assign_attributes(changes) }

    if @user.uses_alias? && !result.uses_alias?
      "An alias cannot be removed once it is in use."
    # A blank value casts to nil, which the NOT NULL column would turn into a 500.
    elsif changes.key?(:uses_alias) && result.uses_alias.nil?
      "uses-alias must be true or false."
    elsif result.uses_alias? && (result.alias_first_name.blank? || result.alias_last_name.blank?)
      "An alias needs a first and last name."
    end
  end

  # UserSerializer reads user_attributes, both has_many relationships and the
  # grants' languages, so every row costs extra queries unless preloaded here.
  def paginated(scope)
    scope
      .includes(:user_attributes, :tools, :user_training_tips, resource_score_permissions: :language)
      .order(*sort_order)
      .limit(page_size)
      .offset((page_number - 1) * page_size)
  end

  # id always comes last so rows that tie keep a fixed order and paging is
  # stable. An unknown field is refused rather than ignored, like
  # filter[access]: a typo would otherwise look like a sort that did nothing.
  def sort_order
    raw = params[:sort]
    return [:id] if raw.blank?

    raise InvalidRequestError, "sort must be a comma-separated string" unless raw.is_a?(String)

    clauses = raw.split(",").map do |field|
      field = field.strip
      column = SORTABLE_COLUMNS[field.delete_prefix("-")]
      raise InvalidRequestError, UNKNOWN_SORT_ERROR unless column

      Arel.sql("#{column} #{field.start_with?("-") ? "DESC" : "ASC"} NULLS LAST")
    end

    clauses << :id
  end

  # One case-insensitive substring match across the name and email columns,
  # which is what an admin picking a user out of a list actually types. email is
  # citext so ILIKE on it is redundant, but keeping the clause uniform is
  # clearer than special-casing one column.
  #
  # An alias user matches on the alias only: a hit on their real name or email
  # would reveal who is behind it.
  def filtered_users
    scope = User.all
    term = search_term

    if term
      pattern = "%#{User.sanitize_sql_like(term)}%"
      scope = scope.where(uses_alias: false).where(
        "email ILIKE :term OR name ILIKE :term OR first_name ILIKE :term OR last_name ILIKE :term",
        term: pattern
      ).or(
        scope.where(uses_alias: true).where("CONCAT_WS(' ', alias_first_name, alias_last_name) ILIKE ?", pattern)
      )
    end

    countries = country_filter
    # Subquery, not a join: a join would repeat users granted two of the
    # selected countries and break the page count.
    if countries.any?
      scope = scope.where(
        id: ResourceScorePermission.where(country: countries).select(:user_id)
      )
    end

    # Subquery for the same reason as the country filter: a user holding several
    # grants must not repeat.
    if dashboard_access_filter?
      scope = scope.where(admin: true).or(
        scope.where(id: ResourceScorePermission.select(:user_id))
      )
    end

    scope
  end

  # filter[access]=dashboard -- admins and anyone holding a grant. Opt-in, so
  # the default listing is unchanged. An unknown value is refused rather than
  # ignored: a typo would otherwise return the full list looking like the
  # dashboard one.
  def dashboard_access_filter?
    value = filter_param(:access).presence
    return false unless value
    return true if value == "dashboard"

    raise InvalidRequestError, "filter[access] must be \"dashboard\""
  end

  # filter[country][]=mx&filter[country][]=us -- OR within the facet. Downcased
  # because grants are stored lowercase and the client sends uppercase.
  def country_filter
    raw = nested_param(:filter, :country)
    return [] if raw.blank?

    Array(raw).filter_map { |code| code.to_s.strip.downcase.presence }.uniq
  end

  def search_term
    nested_param(:filter, :search)&.strip.presence
  end

  def page_number
    [nested_param(:page, :number).to_i, 1].max
  end

  def page_size
    requested = nested_param(:page, :size).to_i
    return DEFAULT_PAGE_SIZE unless requested.positive?

    [requested, MAX_PAGE_SIZE].min
  end

  # ?page=2 and ?filter=dan are not the nested JSON:API shape. Reading a scalar
  # as absent keeps a malformed query string a 200 with defaults, rather than a
  # 500 from indexing into a String.
  def nested_param(key, subkey)
    container = params[key]
    container.is_a?(ActionController::Parameters) ? container[subkey] : nil
  end
end
