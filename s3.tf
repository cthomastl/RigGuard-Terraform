terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

# Configure the AWS Provider
provider "aws" {
  region = "us-east-2"
}
resource "aws_s3_bucket" "rig-guard-ui-ct-2026" {
  bucket = "${local.env_name}-ui-2026"
}

# This is the separate resource for hosting logic in v6.0
resource "aws_s3_bucket_website_configuration" "rig-guard-config" {
  bucket = aws_s3_bucket.rig-guard-ui-ct-2026.id

  index_document {
    suffix = "index.html"
  }

  error_document {
    key = "index.html" # Essential for React/Vite routing
  }
}
# Unlocks the bucket so it CAN be public
resource "aws_s3_bucket_public_access_block" "public_access" {
  bucket = aws_s3_bucket.rig-guard-ui-ct-2026.id

  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

# Grant "Read" permission to everyone on the internet
resource "aws_s3_bucket_policy" "allow_public_access" {
  bucket = aws_s3_bucket.rig-guard-ui-ct-2026.id
  depends_on = [aws_s3_bucket_public_access_block.public_access]
  policy = jsonencode({
    Version = "2012-10-17"
    
    Statement = [
      {
        Sid       = "PublicReadGetObject"
        Effect    = "Allow"
        Principal = "*"
        Action    = "s3:GetObject"
        Resource  = "${aws_s3_bucket.rig-guard-ui-ct-2026.arn}/*"
      },
    ]
  })
}