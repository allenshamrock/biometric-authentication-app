# ── WAF Web ACL ───────────────────────────────────────────────────────────────
# Must use provider alias us_east_1 — CloudFront WAFs must be in us-east-1
# regardless of where other resources live.
#
# Four rules:
#   1. AWS Common Rule Set   — XSS, LFI, RFI, and other OWASP Top 10
#   2. SQL Injection Rules   — blocks SQLi attempts on your FastAPI endpoints
#   3. Known Bad Inputs      — Log4Shell, SSRF, Spring4Shell
#   4. Rate limiting         — 100 requests per 5 min per IP (brute force protection)
resource "aws_wafv2_web_acl" "main" {
  provider    = aws.us_east_1
  name        = "${var.app_name}-waf"
  description = "WAF for ${var.app_name} — managed rules + rate limiting"
  scope       = "CLOUDFRONT"

  default_action {
    allow {}
  }

  # Rule 1: AWS Common Rule Set
  rule {
    name     = "AWSManagedRulesCommonRuleSet"
    priority = 1

    override_action { none {} }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.app_name}-CommonRuleSet"
      sampled_requests_enabled   = true
    }
  }

  # Rule 2: SQL Injection protection
  # Important: your /auth/signup and /auth/login endpoints receive user input
  rule {
    name     = "AWSManagedRulesSQLiRuleSet"
    priority = 2

    override_action { none {} }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesSQLiRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.app_name}-SQLiRuleSet"
      sampled_requests_enabled   = true
    }
  }

  # Rule 3: Known Bad Inputs (Log4Shell, SSRF, Spring4Shell)
  rule {
    name     = "AWSManagedRulesKnownBadInputsRuleSet"
    priority = 3

    override_action { none {} }

    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
        vendor_name = "AWS"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.app_name}-KnownBadInputs"
      sampled_requests_enabled   = true
    }
  }

  # Rule 4: Rate limiting
  # 100 requests per 5 minutes per IP.
  # Protects /auth/biometric/login from credential stuffing.
  rule {
    name     = "RateLimitPerIP"
    priority = 4

    action { block {} }

    statement {
      rate_based_statement {
        limit              = 100
        aggregate_key_type = "IP"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "${var.app_name}-RateLimitPerIP"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "${var.app_name}-waf"
    sampled_requests_enabled   = true
  }

  tags = { Name = "${var.app_name}-waf" }
}
