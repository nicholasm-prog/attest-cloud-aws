# ai-gateway

Governed access to **Amazon Bedrock**, AWS's managed model service. No model is self-hosted.

```
client --SigV4--> HTTP API  POST /ai/ask --> gateway Lambda (private subnets)
   --PrivateLink--> bedrock-runtime VPC endpoint --> one allow-listed, in-region model
                         \--> Bedrock Guardrail on every call
                         \--> invocation logs --> KMS-encrypted CloudWatch log group
```

## Controls

| Control | How | SOC 2 |
|---|---|---|
| Only approved callers | `POST /ai/ask` requires IAM (SigV4) signing | CC6.1 |
| Only one approved model | The Lambda role and the endpoint policy allow `bedrock:InvokeModel` on one foundation-model ARN, and nothing else in Bedrock | CC6.1 |
| Data stays in the region | `model_id` must be an in-region model; cross-region and global inference profiles (`us.`, `eu.`, `global.` …) fail validation | C1.1 |
| No public internet path | Interface VPC endpoint for `bedrock-runtime`, with private DNS; the Lambda's only egress is HTTPS to that endpoint | CC6.6 |
| Content and data rules | A Bedrock Guardrail on every call:<br>- harmful-content filters at HIGH<br>- prompt-attack filter at HIGH<br>- **blocks** credentials, government IDs and payment/bank numbers<br>- **masks** emails, phones, addresses and names | CC6.1, C1.1 |
| Pinned policy version | The gateway uses a numbered guardrail version, never `DRAFT` | CC8.1 |
| Audit trail | Bedrock model invocation logging (prompts and answers) to a KMS-encrypted log group kept 365 days. The Lambda logs only metadata (model, token counts, blocked or not), never prompts | CC7.2 |
| Encryption | One customer-managed KMS key (rotated) for invocation logs, Lambda logs, Lambda environment and the guardrail | CC6.7 |
| Cost and abuse limits | Prompt capped at 4,000 characters, output at `max_output_tokens`, Lambda concurrency at 2, API throttled at 5 requests/s | A1.1 |
| Error alerting | Lambda errors alarm to the security SNS topic | CC7.3 |

## What AWS says happens to the data

Per AWS's Bedrock documentation (check the current version before using real company data):
- Prompts and answers are **not used to train models**, and are **not shared with model providers**.
- Bedrock **does not store** them. The only copy is the invocation log in your own account.

## Inputs

| Name | Description |
|---|---|
| `name_prefix` | Prefix for resource names |
| `model_id` | The one allowed in-region model ID, for example `amazon.nova-micro-v1:0` |
| `max_output_tokens` | Output cap per request (64–2048) |
| `lambda_source_dir`, `build_dir` | Gateway code and zip location |
| `vpc_id`, `private_subnet_ids` | From the `network` module |
| `api_id`, `api_execution_arn` | From `secure-serverless-app` |
| `log_retention_days` | 365 or more |
| `security_alerts_topic_arn` | From `security-baseline` |

## Notes

- **Model access:** Amazon Nova models work without a request form. Anthropic (Claude) models need a one-time use-case form in the Bedrock console before the first call. To switch models, change `model_id` in `envs/dev/main.tf` through a pull request.
- **Cost:** the interface endpoint costs about $7.30/month (one AZ) plus data processing. Nova Micro is billed per token, and a demo costs cents.
- **Account-wide setting:** model invocation logging is one setting per account and region. This module owns it.
- **Try it** with SigV4-signed requests, for example using `awscurl` and your SSO profile:
  ```
  awscurl --service execute-api --region us-east-1 --profile attestcloud-admin -X POST -d '{"prompt":"Explain least privilege in one sentence."}' <ai_ask_url>
  ```
