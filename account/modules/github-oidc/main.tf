# Lets AWS trust identity tokens issued by GitHub Actions.
# Only one per URL per account: every project's deploy roles trust this one.
# Who may actually get in is decided by each role's trust policy ("sub" condition).
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"  # must equal the token's "iss"
  client_id_list = ["sts.amazonaws.com"]                          # allowed "aud" values
}
