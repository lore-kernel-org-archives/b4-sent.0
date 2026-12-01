From: Yu Gao <SuperSkidder@qq.com>
Date: Wed, 02 Dec 2026 01:18:16 +0800
Subject: [PATCH net v3 1/3] net: lapb: drop lapb_list_lock before waiting
 for users
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-lapb-unlock-v3-v3-1-65b6ce65141b@qq.com>
References: <20261202-lapb-unlock-v3-v3-0-65b6ce65141b@qq.com>
In-Reply-To: <20261202-lapb-unlock-v3-v3-0-65b6ce65141b@qq.com>
To: Martin Schiller <ms@dev.tdt.de>, netdev@vger.kernel.org
Cc: Hillf Danton <hdanton@sina.com>, 
 "David S. Miller" <davem@davemloft.net>, Simon Horman <horms@kernel.org>, 
 Xie He <xie.he.0141@gmail.com>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 Eric Dumazet <edumazet@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Willem de Bruijn <willemb@google.com>, 
 syzbot+8328573e4d0514392471@syzkaller.appspotmail.com, 
 linux-doc@vger.kernel.org, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, linux-x25@vger.kernel.org, 
 syzbot+059a2795ad4cff2a2695@syzkaller.appspotmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796145501; l=1704;
 i=SuperSkidder@qq.com; s=20261125; h=from:subject:message-id;
 bh=J8JVzgbrLLggobhJ7LqnQGAK3PR2Ae6Z2YOD0Ip9b7U=;
 b=zlyvuW6azYYO8DLsfIDHKVsywaeWg7zw9LfllAcP2jS2QiDNv40dlzHIsVAOhuHXShWNu0D30
 VXkmRS9gWDvC3Np5TwgMwQEwIUhx+7kr2NMiVNgadJ8jMIpbmHP7puJ
X-Developer-Key: i=SuperSkidder@qq.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for SuperSkidder@qq.com/20261125 with auth_id=1634
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lapb_unregister() sleeps in usleep_range() under
write_lock_bh(&lapb_list_lock) while waiting for other users of the
control block, and then takes lapb->lock under that lock, which adds

  lapb_list_lock --> &lapb->lock

to the cycle syzbot reports in lapb_connect_request().

Unlink the block and drop lapb_list_lock before waiting. Once the
block is unlinked, nothing can look it up and take a new reference.

Found by code inspection. With this patch alone, the syzbot
reproducers still report a cycle; the transmit change later in this
series removes it.

Fixes: b491e6a7391e ("net: lapb: Add locking to the lapb module")
Suggested-by: Willem de Bruijn <willemb@google.com>
Acked-by: Martin Schiller <ms@dev.tdt.de>
Signed-off-by: Yu Gao <SuperSkidder@qq.com>
---
 net/lapb/lapb_iface.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/net/lapb/lapb_iface.c b/net/lapb/lapb_iface.c
index 670e085..1af36fd 100644
--- a/net/lapb/lapb_iface.c
+++ b/net/lapb/lapb_iface.c
@@ -179,9 +179,11 @@ int lapb_unregister(struct net_device *dev)
 	if (!lapb)
 		goto out;
 	lapb_put(lapb);
+	__lapb_remove_cb(lapb);
+	write_unlock_bh(&lapb_list_lock);
 
 	/* Wait for other refs to "lapb" to drop */
-	while (refcount_read(&lapb->refcnt) > 2)
+	while (refcount_read(&lapb->refcnt) > 1)
 		usleep_range(1, 10);
 
 	spin_lock_bh(&lapb->lock);
@@ -197,10 +199,8 @@ int lapb_unregister(struct net_device *dev)
 	timer_delete_sync(&lapb->t1timer);
 	timer_delete_sync(&lapb->t2timer);
 
-	__lapb_remove_cb(lapb);
-
 	lapb_put(lapb);
-	rc = LAPB_OK;
+	return LAPB_OK;
 out:
 	write_unlock_bh(&lapb_list_lock);
 	return rc;

-- 
Git-157)

