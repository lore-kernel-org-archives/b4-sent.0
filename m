From: Weidong Wang <weidongw@illinois.edu>
Date: Sat, 28 Nov 2026 21:17:06 -0600
Subject: [PATCH net] cxgb4: reject zero-length write to the MPS trace
 debugfs files
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261128-kbug-l007-v1-1-1ec16a441e68@illinois.edu>
X-B4-Tracking: v=1; b=H4sIADGZC2sC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDQyML3eyk0nTdHAMDc92kJDNTS0uLREtLQwMloPqCotS0zAqwWdFKeak
 lSrEQweLSpKzU5BKQKUq1tQD3C6D1cgAAAA==
X-Change-ID: 20261128-kbug-l007-bb65998a9910
To: Potnuri Bharat Teja <bharat@chelsio.com>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Hariprasad Shenai <hariprasad@chelsio.com>, netdev@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795922233; l=2547;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=2kFuxM/xe28mh7B9s1uO1GCOmx5XKDm0gsHeMkhZFe0=;
 b=9n2eA1Rop3LiRbpjXhV+/2PJBgcbxs9+L8NIlPtJjJuTmiF7sdqHWCCTIV8dOcw5SWeS/dMP0
 tblUGIOtyyfCR+sKI9sE3zcKBIK+kOQuJLptpt+E9yL6kYlkeDbOAcn
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mps_trc_write(), the write handler of the trace0..trace3 debugfs files,
only rejects writes longer than 1024 bytes. For a zero-length write it
allocates count + 1 = 1 byte, copies nothing and then strips a trailing
newline with:

	if (s[count - 1] == '\n')
		s[count - 1] = '\0';

With count == 0 this reads s[-1], one byte before the allocation, and
writes a NUL there if that byte happens to be a newline. vfs_write() and
the debugfs proxy pass a zero count through to the handler.

Return -EINVAL for a zero-length write, as mbox_write() in the same file
already does. An empty string is not a valid trace filter anyway: with
no port given the parser ends at the inval label and returns -EINVAL.

The files are mode 0600, so only root can trigger this.

Found by code inspection with an AI-assisted source scanner.

The fix and this changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Fixes: 8e3d04fd7d70 ("cxgb4: Add MPS tracing support")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Design choice: reject count == 0 with -EINVAL instead of guarding the
newline strip with "count &&". mbox_write() in the same file already
does this, and an empty filter string fails with -EINVAL later anyway
(tp.port stays TRC_PORT_NONE). The one visible difference is that an
empty write no longer writes MPS_TRC_CFG_A before failing.

The pending net-next "cxgb4: extend debugfs support for T7 adapters"
touches the top of mps_trc_write() but not these lines.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/chelsio/cxgb4/cxgb4_debugfs.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/chelsio/cxgb4/cxgb4_debugfs.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/net/ethernet/chelsio/cxgb4/cxgb4_debugfs.c b/drivers/net/ethernet/chelsio/cxgb4/cxgb4_debugfs.c
index f521737d1275..7ffe818ee000 100644
--- a/drivers/net/ethernet/chelsio/cxgb4/cxgb4_debugfs.c
+++ b/drivers/net/ethernet/chelsio/cxgb4/cxgb4_debugfs.c
@@ -1429,6 +1429,8 @@ static ssize_t mps_trc_write(struct file *file, const char __user *buf,
 	 */
 	if (count > 1024)
 		return -EFBIG;
+	if (!count)
+		return -EINVAL;
 	p = s = kzalloc(count + 1, GFP_USER);
 	if (!s)
 		return -ENOMEM;

---
base-commit: 28a371228d4eb4857cc31eeb1a0d7d01e9c3ea2f
change-id: 20261128-kbug-l007-bb65998a9910

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

