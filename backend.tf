# 注: backend ブロック内では変数（var.*）やローカル値（local.*）は使用不可。
#      Terraform仕様により、backend設定はリテラル値のみ許容される。
terraform {
  backend "s3" {
    bucket  = "bedrock-slack-assistant-terraform-state"
    key     = "terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}
