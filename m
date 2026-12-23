From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 16:07:38 -0600
Subject: [PATCH] ipmi:msghandler: Zero the recv msg on allocation
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l2828-v1-1-abcddeeea2ba@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAClGLGsC/yXMTQ5AMBBA4avIrDXR8RNxFbFQHQyCtIik6d0Vy
 2/xngNLhslCFTkwdLHlbQ2QcQTd2K4DCdbBgAkWEjEVszoHsWCJpdAqK1qdUi4lQgh2Qz3f36x
 ufttTTdQd7wG8fwA18ECHbgAAAA==
X-Change-ID: 20261223-kbug-l2828-db46ad3e5112
To: Corey Minyard <corey@minyard.net>
Cc: openipmi-developer@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798063657; l=1488;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=epHRkVhrWghnVHslk7H27lUI8U2ibvjTBFMGnKoWJuk=;
 b=1yLx1rnL6fjo471C3f2aWY552Yy28wccsKiIOB5W4lYmZXMbWgkx5u4h9jQ3MZ6fAG7cyfmon
 a+HYgJuFTshCD6thldUFPdI88ip4/DAMIJrC+cY9jsIh07AT2uXpMIz
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ipmi_alloc_recv_msg() does not zero the message, and several receive
paths fill the address member by member, leaving its padding
uninitialized. handle_recv() copies the whole address to user space, so
stale heap data reaches readers of /dev/ipmiN. Allocate it zeroed.

Found by a static analysis tool.

Fixes: 1da177e4c3f4 ("Linux-2.6.12-rc2")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/char/ipmi/ipmi_msghandler.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/char/ipmi/ipmi_msghandler.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/char/ipmi/ipmi_msghandler.c b/drivers/char/ipmi/ipmi_msghandler.c
index f80d16dce449..c60bb4cdbc7a 100644
--- a/drivers/char/ipmi/ipmi_msghandler.c
+++ b/drivers/char/ipmi/ipmi_msghandler.c
@@ -5319,7 +5319,7 @@ static struct ipmi_recv_msg *ipmi_alloc_recv_msg(struct ipmi_user *user)
 		}
 	}
 
-	rv = kmalloc_obj(struct ipmi_recv_msg, GFP_ATOMIC);
+	rv = kzalloc_obj(struct ipmi_recv_msg, GFP_ATOMIC);
 	if (!rv) {
 		if (user)
 			atomic_dec(&user->nr_msgs);

---
base-commit: eecd158fbf8ab790be161d623c0f2a963171d62a
change-id: 20261223-kbug-l2828-db46ad3e5112

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

