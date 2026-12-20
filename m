From: Zijie Zhao <zzjas98@gmail.com>
Date: Sun, 20 Dec 2026 16:37:31 -0600
Subject: [PATCH] drbd: Free unused csums/verify tfm in drbd_adm_net_opts()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-kbug-l3346-v1-1-fc81d0684e8c@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKpYKGsC/yXMTQ5AMBBA4avIrDVh/MZVxKJlyiBIqyIRd1csv
 8V7F1gyTBaq4AJDB1teF484DKAd5NKT4M4bMMI8RozEpFwv5iRJc1FKqbKs1FoXCD7YDGk+v1n
 d/LZOjdTu7wHu+wH0L586bgAAAA==
X-Change-ID: 20261220-kbug-l3346-8aab558fff72
To: Philipp Reisner <philipp.reisner@linbit.com>, 
 Lars Ellenberg <lars.ellenberg@linbit.com>, 
 =?utf-8?q?Christoph_B=C3=B6hmwalder?= <christoph.boehmwalder@linbit.com>, 
 Jens Axboe <axboe@kernel.dk>
Cc: drbd-dev@lists.linux.dev, linux-block@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zijie Zhao <zzjas98@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797806252; l=1608;
 i=zzjas98@gmail.com; s=20261209; h=from:subject:message-id;
 bh=+BsGMQ9JtPKPK2UD/4w9mIR0I4muog7tUL/vvTi7e9M=;
 b=LYCns5soaTKkkblNaPVukwlUMFQJy46/0nDJMomgEE43vieXahJ+m1yRhBetQIT38IhVzlv3Q
 2XrcFG2JaI2DKRt6cGB3KFHX1oNcQlMXyG9Rb+ZhCzhKJoNSqSXeQQy
X-Developer-Key: i=zzjas98@gmail.com; a=ed25519;
 pk=HjBxYGLAafapgD/ZkFAPuZPQft4Em3KsG+24pbfhdm4=
X-Endpoint-Received: by B4 Relay for zzjas98@gmail.com/20261209 with auth_id=1816
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A net-options update can allocate a new csums or verify transform that
it then does not install because a resync or online verify is running.
The success path does not free that transform, so it is leaked. Free it.

Found by a static analysis tool.

Fixes: 0fd0ea064c30 ("drbd: Consider all crypto options in connect and in net-options")
Fixes: 4e54202c982a ("drbd: rework the netlink core for DRBD 9")
Signed-off-by: Zijie Zhao <zzjas98@gmail.com>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/block/drbd/drbd_nl.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/block/drbd/drbd_nl.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/block/drbd/drbd_nl.c b/drivers/block/drbd/drbd_nl.c
index a1db06d6e0b9..97f9d013fa0f 100644
--- a/drivers/block/drbd/drbd_nl.c
+++ b/drivers/block/drbd/drbd_nl.c
@@ -4632,6 +4632,9 @@ int drbd_adm_net_opts(struct drbd_adm_ctx *adm_ctx)
 		connection->verify_tfm = crypto.verify_tfm;
 		crypto.verify_tfm = NULL;
 	}
+	/* Not installed while a resync or online verify is running */
+	crypto_free_shash(crypto.csums_tfm);
+	crypto_free_shash(crypto.verify_tfm);
 
 	crypto_free_shash(connection->integrity_tfm);
 	connection->integrity_tfm = crypto.integrity_tfm;

---
base-commit: 28528f9c58dca69b99afa308e9e0f5b64693d7a2
change-id: 20261220-kbug-l3346-8aab558fff72

Best regards,
--  
Zijie Zhao <zzjas98@gmail.com>

