# DNS and network vendor fingerprints

Load when interpreting a domain's mail, DNS, CDN or SaaS configuration, or separating an edge address from a possible origin. Use the [claim and evidence contract](recon-operations-playbook.md#claim-and-evidence-contract) for the resulting relationships.

## Capture the observation

For each relevant answer, retain the DNS owner name, record type, complete value, query time in UTC, resolver or dataset, and raw answer/source reference. For passive data, also record the provider's observation time or first/last-seen interval and snapshot age; if unavailable, mark the observation time unknown. Retrieval today does not make an old observation current.

- Keep each hop of a CNAME chain and its terminal A/AAAA answers; identify which hop supports the vendor inference.
- Preserve NXDOMAIN, NOERROR without the requested type, SERVFAIL and timeout separately. A failed query is not evidence that the service is absent.
- TTL is a cache lifetime, not the age of the configuration or proof of a CDN. See [RFC 1035 section 3.2.1](https://www.rfc-editor.org/rfc/rfc1035.html#section-3.2.1).

## Match the right field

- Compare normalized DNS names: case-insensitive, without the terminal root dot. Use exact equality for a documented fixed hostname; for a documented domain suffix, require `host == vendor.example` or `host.endsWith('.vendor.example')`. `vendor.example.attacker.test` and `notvendor.example` do not qualify.
- Apply hostname rules to MX/NS targets, CNAME targets, parsed SPF domain specifications or parsed DMARC destination domains, not arbitrary substrings in a TXT value. Preserve the full record and mechanism; an SPF `include` references another policy and does not establish common ownership. See [RFC 7208 section 5.2](https://www.rfc-editor.org/rfc/rfc7208.html#section-5.2).
- DKIM selectors are chosen by the domain owner. A selector named `google`, `mandrill` or `selector1` alone identifies no vendor; inspect its published key or delegation and, when available, a validated message's signing domain and selector. See [RFC 6376 section 3.1](https://www.rfc-editor.org/rfc/rfc6376.html#section-3.1).
- Distinguish the TXT owner name from its value. Challenge labels often occur in the owner name; vendor-specific token syntax must come from that vendor's current documentation.
- Unmatched or undocumented patterns stay unrecognized. Look up only the candidate provider needed for the decision; retain the documentation URL and access date alongside the match.

## State what the match supports

| State | Required observation | Limit |
|---|---|---|
| Configured | DNS publishes routing, authorization, delegation or a challenge token for the service | May be stale, unused, incomplete or deliberately misleading; passive snapshots establish historical configuration only |
| Observed active | A dated service observation demonstrates the claimed function for this hostname/account, such as a matching tenant response or validated message | State the function and observation time; provider reachability or DNS resolution alone does not demonstrate customer use |
| Vendor-verified domain | Evidence of the vendor's completed domain-verification result, with account/domain and time | A published token alone does not show completion, present subscription or asset ownership |

These are separate claims: an active service need not expose its verification status. MX, NS, SPF and DMARC records respectively describe mail routing, DNS delegation, sender policy and reporting configuration; none establishes the customer's legal identity.

### Examples that change the decision

- **GitHub Pages:** `_github-pages-challenge-<account>.example.com` is the TXT **owner**, with a separate token value. GitHub instructs the user to click **Verify** after publication and retain the record afterward. Report the token as a verification configuration unless completion is independently visible. See [GitHub's verification procedure](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/verifying-your-custom-domain-for-github-pages).
- **Microsoft Intune:** enrollment CNAMEs can remain after a subscription is canceled and continue redirecting enrollment attempts. Their presence supports configured routing, not a current subscription. See [Microsoft's canceled-subscription diagnosis](https://learn.microsoft.com/en-us/troubleshoot/mem/intune/device-enrollment/devices-enroll-canceled-intune-subscription).
- **Amazon CloudFront:** a CNAME to a distribution hostname under `.cloudfront.net` supports routing configured toward CloudFront. Retain the exact distribution name; DNS alone does not prove a working distribution, its account owner or its origin. See [AWS alternate-domain configuration](https://docs.aws.amazon.com/AmazonCloudFront/latest/DeveloperGuide/CreatingCNAME.html).

## Edge-fronted hosts

1. Compare the observed CNAME chain and IP with the candidate provider's current product documentation/address ranges. Keep provider metadata, HTTP indicators and scanner tags as supporting observations with dates; a missing `cdn` tag is not an exclusion.
2. Separate **network operator** from **commercial product**. An ASN can carry multiple services and unrelated tenants. Google, for example, distinguishes Google-owned ranges in `goog.json` from ranges available to customer Cloud resources in `cloud.json`; an ASN name alone does not select either category. See [Google's range definitions](https://cloud.google.com/appengine/docs/standard/outbound-ip-addresses).
3. Use `configured toward <product>` for DNS alone and `served through <product>` only when the observed service supports it. An edge address does not identify the origin, its operator or its physical location.
4. Preserve passive **origin candidates**: DNS observations predating the edge, CT names resolving outside the edge ranges, or matching certificates observed on other addresses. Retain their dates and alternative explanations: migration, retired host, shared certificate or unrelated service. MX and SPF hosts are mail infrastructure, not presumed web origins.
5. A direct request to a candidate IP with the protected hostname in HTTP Host and TLS SNI is [active reconnaissance](../../recon-technique/references/active-recon.md). When in scope, compare the actual hostname-specific response with the protected site and a default/unrelated-host control. A sent request, open port, certificate match or generic page alone does not confirm an origin; record what the returned content supports and leave ambiguity explicit.
