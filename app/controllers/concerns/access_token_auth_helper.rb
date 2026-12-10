module AccessTokenAuthHelper
  BOT_ACCESSIBLE_ENDPOINTS = {
    'api/v1/accounts/conversations' => %w[toggle_status toggle_priority create update],
    'api/v1/accounts/conversations/messages' => ['create'],
    'api/v1/accounts/conversations/assignments' => ['create']
  }.freeze

  def ensure_access_token
    token = extract_access_token
    @access_token = AccessToken.find_by(token: token) if token.present?
  end

  def extract_access_token
    api_access_token_from_headers || bearer_token_from_authorization_header
  end

  def api_access_token_from_headers
    request.headers[:api_access_token].presence ||
      request.headers['Api-Access-Token'].presence ||
      request.headers['HTTP_API_ACCESS_TOKEN'].presence
  end

  def devise_token_auth_bearer?(token)
    decoded = Base64.strict_decode64(token)
    decoded.include?('access-token') && decoded.include?('uid')
  rescue ArgumentError
    false
  end

  def bearer_token_from_authorization_header
    authorization = request.headers['Authorization'].presence || request.headers['HTTP_AUTHORIZATION'].presence
    return if authorization.blank?

    scheme, token = authorization.split(' ', 2)
    token.presence if scheme.present? && scheme.casecmp('Bearer').zero?
  end

  def authenticate_access_token!
    ensure_access_token
    render_unauthorized('Invalid Access Token') && return if @access_token.blank?

    @resource = @access_token.owner
    Current.user = @resource if allowed_current_user_type?(@resource)
  end

  def allowed_current_user_type?(resource)
    return true if resource.is_a?(User)
    return true if resource.is_a?(AgentBot)

    false
  end

  def validate_bot_access_token!
    return if Current.user.is_a?(User)
    return if agent_bot_accessible?

    render_unauthorized('Access to this endpoint is not authorized for bots')
  end

  def agent_bot_accessible?
    BOT_ACCESSIBLE_ENDPOINTS.fetch(params[:controller], []).include?(params[:action])
  end
end
