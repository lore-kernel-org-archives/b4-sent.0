From: Zijie Zhao <zzjas98@gmail.com>
Date: Tue, 01 Dec 2026 21:16:27 -0600
Subject: [PATCH] libnvdimm/security: Reject security commands with missing
 key ids
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-kbug-l936-v1-1-a2e78263625c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAIqND2sC/yXM0QpAMBSA4VfRubbaGS28ilzYHByENqTk3Q2XX
 /39F3hyTB6K6AJHB3te5gCMI7B9PXckuAkGJZVGJVGMZu/ElCdaSKNSSzWi1hmEfnXU8vm9yuq
 3381AdnsHcN8PQbAXum0AAAA=
X-Change-ID: 20261201-kbug-l936-0b24cea11668
To: Dan Williams <djbw@kernel.org>, Vishal Verma <vishal.l.verma@intel.com>, 
 Dave Jiang <dave.jiang@intel.com>, 
 Alison Schofield <alison.schofield@intel.com>
Cc: Ira Weiny <iweiny@kernel.org>, nvdimm@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796181386; l=2063;
 i=zzjas98@gmail.com; s=20261126; h=from:subject:message-id;
 bh=xkD5xIiz5QSp3+QZl7UDp389VTZ9n+yJRnxi3RpCh5Y=;
 b=NGgziqb/Lejz5AxUKU65q++Oe8ZiSzPZ8SajZCphywDU0vPQ5rwb/Mum6ZbFQbvuGpmX+VyZj
 8glxDTjE4xWDfxVfjOzLi/SImmUnM/5RbqsvkftRtwF7xn8PVnalM7J
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=JH1SXIjc6vLfCjl6NzH9q8FTNJnOj4FyHWYhz1uELOE=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261126 with auth_id=1645
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nvdimm_security_store() parses the 'security' attribute with sscanf()
into the uninitialized stack arrays cmd, keystr and nkeystr, but only
rejects a return value below 1. Commands that take key ids are then
parsed with kstrtouint() on keystr and nkeystr according to
ops[i].args, regardless of how many fields sscanf() actually filled.

Writing e.g. "disable" without a key id, or "update 1" without the new
key id, makes kstrtouint() parse uninitialized stack memory that is not
guaranteed to be NUL terminated within the array. If that memory parses
as a number, a key id taken from stale stack contents is passed to the
security operation handler instead of the write failing with -EINVAL,
and the handler proceeds if its state and key checks succeed.

Return -EINVAL when sscanf() converted fewer fields than the matched
command requires.

Found by a static analysis tool.

The fix and this changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Fixes: 03b65b22ada8 ("acpi/nfit, libnvdimm: Add disable passphrase support to Intel nvdimm.")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/nvdimm/security.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/nvdimm/security.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/nvdimm/security.c b/drivers/nvdimm/security.c
index e41f6951ca0f..1fc6c0ad1460 100644
--- a/drivers/nvdimm/security.c
+++ b/drivers/nvdimm/security.c
@@ -534,6 +534,8 @@ ssize_t nvdimm_security_store(struct device *dev, const char *buf, size_t len)
 			break;
 	if (i >= ARRAY_SIZE(ops))
 		return -EINVAL;
+	if (rc < ops[i].args)
+		return -EINVAL;
 	if (ops[i].args > 1)
 		rc = kstrtouint(keystr, 0, &key);
 	if (rc >= 0 && ops[i].args > 2)

---
base-commit: 5a277aa7eb4d4f1f05534d6c3dcb1a9fa4f6b8f2
change-id: 20261201-kbug-l936-0b24cea11668

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

