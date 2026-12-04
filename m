From: Anh Nguyen Hoang <anhnh.4work@gmail.com>
Date: Thu, 03 Dec 2026 20:53:38 -0600
Subject: [PATCH] ipmi:msghandler: Put the interface on the BMC changed
 retry
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-kbug-l1316-v1-1-233b33545491@gmail.com>
X-B4-Tracking: v=1; b=H4sIADErEmsC/yXMQQ5AMBBA0as0s9akrShxFbGgHQxS0iIScXfF8
 i3+vyCgJwxQsgs8HhRocREyYWCGxvXIyUaDEkpLJVI+tXvPZ5lKzXVnTKZtnqkihxisHjs6v1l
 V/w57O6LZ3gPc9wPLvNFtbgAAAA==
X-Change-ID: 20261203-kbug-l1316-6fcc56d75287
To: Corey Minyard <corey@minyard.net>
Cc: openipmi-developer@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 Anh Nguyen Hoang <anhnh.4work@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796352818; l=2284;
 i=anhnh.4work@gmail.com; s=20261127; h=from:subject:message-id;
 bh=sYDNo6HLMDgah4ncD9JmO4eOZ+JR96YwD1jraV8Bv3I=;
 b=aM/UQRLIVS5B5ESpIwng+/wkzGoGLIracgIdxwSHpK2GsJEtYhWka010JSSS6IYgIIL4/S5qC
 9be6SyqfBggDj4xoSLOMWr2ZT5Ps8UGj9ywFJBON1WpNqCxoKAx/U0i
X-Developer-Key: i=anhnh.4work@gmail.com; a=ed25519;
 pk=9NJ/0SKqaFZmt1/I5XY11TZSNY2ys6RWB3gvqzrLHmI=
X-Endpoint-Received: by B4 Relay for anhnh.4work@gmail.com/20261127 with auth_id=1662
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When __bmc_get_device_id() is called without an interface, it takes a
reference on the first interface of the BMC. If the BMC's device id or
GUID has changed, it re-registers the BMC and jumps back to
retry_bmc_lock without dropping that reference, so the interface is
never freed. Drop the reference before retrying, as the other retry in
this function does.

Found by a static analysis tool.

Fixes: b2cfd8ab4add ("ipmi: Rework device id and guid handling to catch changing BMCs")
Signed-off-by: Anh Nguyen Hoang <anhnh.4work@gmail.com>
---
Runtime test: QEMU, x86_64 defconfig + IPMI_HANDLER + IPMI_SI +
KPROBE_EVENTS, on next-20261202 (its ipmi_msghandler.c is the same as
the one in ipmi for-next). A scripted BMC behind ipmi-bmc-extern changes
its product id while the guest runs. A read of ipmi_bmc.0/product_id by
uid 1000 then takes this retry. The interface is then removed through
the ipmi_si hotmod parameter, with kprobes on ipmi_unregister_smi() and
intf_free().
Before the patch: the refcount is 2 when entering ipmi_unregister_smi()
and intf_free() is never called.
After the patch: the refcount is 1 and intf_free() is called.
Same result with two KCS interfaces on one BMC. With an unchanged BMC,
both kernels free the interface.

This patch was drafted with AI assistance (Claude, claude-fable-5-2).

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/char/ipmi/ipmi_msghandler.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/char/ipmi/ipmi_msghandler.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/char/ipmi/ipmi_msghandler.c b/drivers/char/ipmi/ipmi_msghandler.c
index 52e95e1949b9..f80d16dce449 100644
--- a/drivers/char/ipmi/ipmi_msghandler.c
+++ b/drivers/char/ipmi/ipmi_msghandler.c
@@ -2770,6 +2770,7 @@ static int __bmc_get_device_id(struct ipmi_smi *intf, struct bmc_device *bmc,
 			 * the next interface for the BMC.
 			 */
 			mutex_unlock(&intf->bmc_reg_mutex);
+			kref_put(&intf->refcount, intf_free);
 			mutex_lock(&bmc->dyn_mutex);
 			goto retry_bmc_lock;
 		}

---
base-commit: 551bbbed906516e04956e4de0896fb8c1317ea86
change-id: 20261203-kbug-l1316-6fcc56d75287

Best regards,
--  
Anh Nguyen Hoang <anhnh.4work@gmail.com>

