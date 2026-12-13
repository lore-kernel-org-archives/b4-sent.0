From: Slava Birin <slavabirin1@yandex.ru>
Date: Sun, 13 Dec 2026 01:42:33 +0100
Subject: [PATCH net] ppp: prevent reconnecting channel during unregister
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-ppp-fix-unregister-connect-race-v1-1-448e1738143b@yandex.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWNSw7CMAxEr1J5jaUkIH5XQSySMBSzcCMnRUhV7
 06A5RvNvFmowgSVzsNChpdUmbSD3wyUH1FHsNw6U3Bh74PfcimF7/LmWQ2j1AbjPKkiN7aYwS7
 FncMxp8MpULcUQ6//Hi6kaHT9h3VOzz76umldP4L/+RaIAAAA
X-Change-ID: 20261213-ppp-fix-unregister-connect-race-0ba40e8cb792
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: linux-ppp@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Qingfang Deng <dqfext@gmail.com>, 
 syzbot+3b775de8f788645b9a61@syzkaller.appspotmail.com, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797122553; l=3279;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=vS1BgNmUWitliTf80+cdwbVBzRlHV5t24qwPtyc+T4A=;
 b=P3x3sERhKqGNVy8O0iYK3CKdagQNfIXycKGiH5zDRWaWqcyvdAsRGZL4JYDtxWQXh1IGbcur1
 /3URLpK6ZsCCsBh8PRuPTZ40so4XTTr0Ji9RwptqBHDzhC3hvwbAWGg
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After commit 6a196e83a1a7 ("ppp: disconnect channel before nullifying
pch->chan"), ppp_unregister_channel() calls ppp_disconnect_channel()
before clearing pch->chan. Between those steps, a concurrent
PPPIOCCONNECT can still re-attach pch to a ppp unit because pch->file.dead
is not set yet and pch->chan is still non-NULL. Clearing pch->chan then
causes a NULL pointer dereference in ppp_push(). Similarly, dropping
pch->upl before list_del_rcu() in ppp_disconnect_channel() allows a
concurrent disconnect to race with unregister before synchronize_net()
completes.

Mark pch->file.dead under pch->upl at the start of
ppp_unregister_channel() and reject dead channels in ppp_connect_channel()
with -ENOTCONN. Keep pch->upl held across ppp_lock(ppp) and
list_del_rcu() in ppp_disconnect_channel(), and ensure synchronize_net()
runs in ppp_unregister_channel() before clearing pch->chan.

Reported-by: syzbot+3b775de8f788645b9a61@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=3b775de8f788645b9a61
Fixes: 6a196e83a1a7 ("ppp: disconnect channel before nullifying pch->chan")
Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
 drivers/net/ppp/ppp_generic.c | 15 ++++++++++++---
 1 file changed, 12 insertions(+), 3 deletions(-)

diff --git a/drivers/net/ppp/ppp_generic.c b/drivers/net/ppp/ppp_generic.c
index 29847dc4b..d722f0442 100644
--- a/drivers/net/ppp/ppp_generic.c
+++ b/drivers/net/ppp/ppp_generic.c
@@ -3092,11 +3092,16 @@ ppp_unregister_channel(struct ppp_channel *chan)
 
 	chan->ppp = NULL;
 
+	spin_lock(&pch->upl);
+	pch->file.dead = 1;
+	spin_unlock(&pch->upl);
+
 	/*
 	 * This ensures that we have returned from any calls into
 	 * the channel's start_xmit or ioctl routine before we proceed.
 	 */
-	ppp_disconnect_channel(pch);
+	if (ppp_disconnect_channel(pch))
+		synchronize_net();
 	mutex_lock(&pch->chan_sem);
 	spin_lock_bh(&pch->downl);
 	pch->chan = NULL;
@@ -3110,7 +3115,6 @@ ppp_unregister_channel(struct ppp_channel *chan)
 
 	ppp_unbridge_channels(pch);
 
-	pch->file.dead = 1;
 	wake_up_interruptible(&pch->file.rwait);
 
 	ppp_release_channel(pch);
@@ -3603,6 +3607,9 @@ ppp_connect_channel(struct channel *pch, int unit)
 		goto out;
 	dev = netdev_from_priv(ppp);
 	spin_lock(&pch->upl);
+	ret = -ENOTCONN;
+	if (pch->file.dead)
+		goto outl;
 	ret = -EINVAL;
 	if (rcu_dereference_protected(pch->ppp, lockdep_is_held(&pch->upl)) ||
 	    rcu_dereference_protected(pch->bridge, lockdep_is_held(&pch->upl)))
@@ -3652,7 +3659,6 @@ ppp_disconnect_channel(struct channel *pch)
 
 	spin_lock(&pch->upl);
 	ppp = rcu_replace_pointer(pch->ppp, NULL, lockdep_is_held(&pch->upl));
-	spin_unlock(&pch->upl);
 	if (ppp) {
 		/* remove it from the ppp unit's list */
 		ppp_lock(ppp);
@@ -3660,6 +3666,9 @@ ppp_disconnect_channel(struct channel *pch)
 		if (--ppp->n_channels == 0)
 			wake_up_interruptible(&ppp->file.rwait);
 		ppp_unlock(ppp);
+	}
+	spin_unlock(&pch->upl);
+	if (ppp) {
 		synchronize_net();
 		ppp_release_interface(ppp);
 		err = 0;

---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261213-ppp-fix-unregister-connect-race-0ba40e8cb792

Best regards,
--  
Slava Birin <slavabirin1@yandex.ru>

