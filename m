From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 16:07:49 -0600
Subject: [PATCH] ipmi: bt-bmc: Return 0 from a zero-length read
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l2322-v1-1-de40ee971595@illinois.edu>
X-B4-Tracking: v=1; b=H4sIADRGLGsC/yXMTQ5AMBBA4avIrDVhGr9XEQvawSBIqyIRd1csv
 8V7F1gyTBbK4AJDB1teF484DEANzdKTYO0NGGEaI0oxta4XM0pEUVCmZaFynSYKfLAZ6vj8ZlX
 927p2JLW/B7jvB0ZvT6xuAAAA
X-Change-ID: 20261223-kbug-l2322-9e7d39c8d65c
To: Corey Minyard <corey@minyard.net>
Cc: =?utf-8?q?C=C3=A9dric_Le_Goater?= <clg@kaod.org>, 
 Joel Stanley <joel@jms.id.au>, Arnd Bergmann <arnd@arndb.de>, 
 Jeremy Kerr <jk@ozlabs.org>, openipmi-developer@lists.sourceforge.net, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798063668; l=1410;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=y9JhEkZpUOl7XMUeZcd/VRnzBJ43cE8VtDPOxNNSyuk=;
 b=IukNBdRT+yWoXRUqGf/h8x9G86iI+T0vcc9vlcR/w7IPgNWKuyx6y4mbEUNqrI77bkBQTo4lN
 X0Kor7xH8aGDqvFzLzuQ4D3GQASU2h2u6Fl/eL7OlOmkMJEcCs0DI7N
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

bt_bmc_read() limits the frame length to the user buffer with
"len = count - 1", where len is a u8. For a read of 0 bytes this wraps
to 255, so 256 bytes are copied to a user buffer of size 0. Return 0
before waiting for a request when count is 0.

Found by a static analysis tool.

Fixes: 54f9c4d0778b ("ipmi: add an Aspeed BT IPMI BMC driver")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/char/ipmi/bt-bmc.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/char/ipmi/bt-bmc.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/char/ipmi/bt-bmc.c b/drivers/char/ipmi/bt-bmc.c
index a179d4797011..b7f6cfee0fdc 100644
--- a/drivers/char/ipmi/bt-bmc.c
+++ b/drivers/char/ipmi/bt-bmc.c
@@ -184,6 +184,9 @@ static ssize_t bt_bmc_read(struct file *file, char __user *buf,
 
 	WARN_ON(*ppos);
 
+	if (!count)
+		return 0;
+
 	if (wait_event_interruptible(bt_bmc->queue,
 				     bt_inb(bt_bmc, BT_CTRL) & BT_CTRL_H2B_ATN))
 		return -ERESTARTSYS;

---
base-commit: eecd158fbf8ab790be161d623c0f2a963171d62a
change-id: 20261223-kbug-l2322-9e7d39c8d65c

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

