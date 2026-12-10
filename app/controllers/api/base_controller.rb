class Api::BaseController < ApplicationController
  include AccessTokenAuthHelper
  respond_to :json
  before_action :authenticate_access_token!, if: :authenticate_by_access_token?
  before_action :validate_bot_access_token!, if: :authenticate_by_access_token?
  before_action :authenticate_user!, unless: :authenticate_by_access_token?

  private

  def authenticate_by_access_token?
    token = extract_access_token
    return false if token.blank?
    # DeviseTokenAuth also sends Authorization: Bearer <base64 of its own headers>.
    # That is not an API access token; the session headers must authenticate the request.
    return false if devise_token_auth_bearer?(token) && api_access_token_from_headers.blank?

    true
  end

  def check_authorization(model = nil)
    model ||= controller_name.classify.constantize

    authorize(model)
  end

  def check_admin_authorization?
    raise Pundit::NotAuthorizedError unless Current.account_user.administrator?
  end
end
