From: Yu Gao <evangao.dev@foxmail.com>
Date: Tue, 22 Dec 2026 13:16:34 +0800
Subject: [PATCH net] psp: restore psd->generation when key_rotate() fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-wave1a-psp-v1-1-d4cc416fc89b@foxmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWM0QrCMAxFf2Xk2aCNMpm/IntIa+oiWEczpzD27
 7bu8RzuPQuYZBWDS7NAlllNX6mA2zUQBk53Qb0VBjpQ64gI/Qk/PItjHG3ENp7jMUTqqHNQPmO
 WqN9/7wpJJug3aW//kDDVUp15NkGfOYWhqjLcP1nTVoZ1/QHlwde+lwAAAA==
X-Change-ID: 20261222-b4-wave1a-psp-6f7f3cf29291
To: Willem de Bruijn <willemdebruijn.kernel@gmail.com>, 
 Jakub Kicinski <kuba@kernel.org>, netdev@vger.kernel.org, 
 Daniel Zahka <daniel.zahka@gmail.com>
Cc: Bhargava Marreddy <bhargava.marreddy@broadcom.com>, 
 Kiran Kella <kiran.kella@broadcom.com>, 
 Akhilesh Samineni <akhilesh.samineni@broadcom.com>, 
 Eric Dumazet <edumazet@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 "David S. Miller" <davem@davemloft.net>, Wei Wang <weiwan@google.com>, 
 Simon Horman <horms@kernel.org>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797916595; l=1550;
 i=evangao.dev@foxmail.com; s=20261125; h=from:subject:message-id;
 bh=h5969o5alrMsD5Z5Ix+fZxQ6l5NI/cZMlAI7C1mqcIU=;
 b=qdfYCmqMK+GSSk6g1bVHEfVNzbJD7HT+II+sdGf6q5WhG/sRZOxSl85k5Rtojmj7NiIeLg1nj
 8WphI6er9wnAd52loQVI0fkL53MWzLbmpFdxDTDK/lxFADUkxqS5+sZ
X-Developer-Key: i=evangao.dev@foxmail.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for evangao.dev@foxmail.com/20261125 with auth_id=1956
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

psp_nl_key_rotate_doit() updates psd->generation to the next candidate
value before calling psd->ops->key_rotate(). If key_rotate() fails, it
returns without calling psp_assocs_key_rotated(), incrementing
psd->stats.rotations, or restoring prev_gen.

For drivers that track key generations and can fail rotation, leaving
the candidate generation in place causes subsequent Rx associations to
use a generation that was never rotated.

Restore psd->generation to prev_gen on key_rotate() failure. Verified
with netdevsim by temporarily returning -EIO from nsim_key_rotate() and
checking the generation returned by PSP_CMD_RX_ASSOC.

Fixes: e78851058b35 ("psp: track generations of device key")
Signed-off-by: Yu Gao <evangao.dev@foxmail.com>
---
 net/psp/psp_nl.c | 4 +++-
 1 file changed, 3 insertions(+), 1 deletion(-)

diff --git a/net/psp/psp_nl.c b/net/psp/psp_nl.c
index cdfc2d72f..1c9e2afb6 100644
--- a/net/psp/psp_nl.c
+++ b/net/psp/psp_nl.c
@@ -511,8 +511,10 @@ int psp_nl_key_rotate_doit(struct sk_buff *skb, struct genl_info *info)
 	psd->generation = (prev_gen + 1) & PSP_GEN_VALID_MASK;
 
 	err = psd->ops->key_rotate(psd, info->extack);
-	if (err)
+	if (err) {
+		psd->generation = prev_gen;
 		goto err_free_ntf;
+	}
 
 	WARN_ON_ONCE((psd->generation && psd->generation == prev_gen) ||
 		     psd->generation & ~PSP_GEN_VALID_MASK);

---
base-commit: 8092f60a2062c617212ef365fc78259a89286a02
change-id: 20261222-b4-wave1a-psp-6f7f3cf29291

Best regards,
--  
Yu Gao <evangao.dev@foxmail.com>

