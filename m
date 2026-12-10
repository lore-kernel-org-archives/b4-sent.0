From: Bin Luo <luob87709@gmail.com>
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH] Bluetooth: ISO: set BT_LISTEN under lock in
 iso_listen_{bis,cis}
Date: Thu, 10 Dec 2026 15:49:16 +0800
Message-ID: <20261210074916.512-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796888956; l=5879;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=ut45CXb0uUTVbgGcRvttMhY0AVD0DwWGwda7iI1qv3A=;
 b=m3+fyJKOGYFmVpY/2bvYFQOeim5eFdjNyEcC5FWG11+AjuiuudwH8pHMTGU4VrE+Uy1r/0SoI
 zhFI6lcHrBCCqufDIsj4HeaAhusa9YzkVDoKAMKMcVjmTKfHu1FSpzM
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

iso_sock_listen() drops sk_lock before calling iso_listen_bis() and only
sets sk->sk_state = BT_LISTEN after iso_listen_bis() has already
released both sk_lock and hdev->lock. This leaves three races:

1. Duplicate BIS listen bypasses -EADDRINUSE: iso_listen_bis() checks
   __iso_get_sock_listen_by_sid() before either socket enters BT_LISTEN.
   Two concurrent listen() calls on separate sockets bound to the same
   (src, dst, bc_sid) both pass the check and create duplicate PA_LINK
   connections and duplicate BT_LISTEN sockets. The same check-then-set
   gap exists in iso_listen_cis(), which drops iso_sk_list.lock before
   setting BT_LISTEN.

2. State resurrection after shutdown() or iso_conn_del(): while sk_lock
   is dropped before/after iso_listen_bis(), a concurrent
   shutdown(SHUT_RDWR) sets SOCK_ZAPPED without disconnecting hcon
   because sk_state is still BT_BOUND, or iso_conn_del() transitions
   sk_state to BT_CLOSED and sets SOCK_ZAPPED. iso_sock_listen() then
   blindly overwrites sk_state = BT_LISTEN, leaving a shut-down or
   closed socket registered as a listener and causing subsequent
   listen() calls for the same address/SID to fail with -EADDRINUSE.

3. Missing hci_conn_drop(hcon) in iso_listen_bis() if iso_chan_add()
   fails after hci_pa_create_sync() took a reference on hcon.

Fix these by checking SOCK_ZAPPED and sk_shutdown, performing the
duplicate listener lookup and BT_LISTEN transition atomically under
iso_sk_list.lock while still holding hdev->lock and sk_lock in
iso_listen_bis() (and under iso_sk_list.lock in iso_listen_cis()), and
dropping hcon if iso_chan_add() fails or a concurrent listener raced.

Fixes: 168e28305b87 ("Bluetooth: iso: Fix circular lock in iso_listen_bis")
Fixes: 555ff78fa719 ("Bluetooth: ISO: Reject concurrent BIS listener setup")
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 net/bluetooth/iso.c | 79 +++++++++++++++++++++++++++++----------------
 1 file changed, 51 insertions(+), 28 deletions(-)

diff --git a/net/bluetooth/iso.c b/net/bluetooth/iso.c
index e945bd2b33e5..1f2c6b2df49a 100644
--- a/net/bluetooth/iso.c
+++ b/net/bluetooth/iso.c
@@ -1484,7 +1484,7 @@ done:
 	return err;
 }
 
-static int iso_listen_bis(struct sock *sk)
+static int iso_listen_bis(struct sock *sk, int backlog)
 {
 	struct iso_conn *conn;
 	struct hci_conn *hcon;
@@ -1502,16 +1502,6 @@ static int iso_listen_bis(struct sock *sk)
 
 	BT_DBG("%pMR -> %pMR (SID 0x%2.2x)", &src, &dst, bc_sid);
 
-	write_lock(&iso_sk_list.lock);
-
-	if (__iso_get_sock_listen_by_sid(&src, &dst, bc_sid))
-		err = -EADDRINUSE;
-
-	write_unlock(&iso_sk_list.lock);
-
-	if (err)
-		return err;
-
 	hdev = hci_get_route(&dst, &src, src_type);
 	if (!hdev)
 		return -EHOSTUNREACH;
@@ -1519,11 +1509,20 @@ static int iso_listen_bis(struct sock *sk)
 	hci_dev_lock(hdev);
 	lock_sock(sk);
 
-	if (sk->sk_state != BT_BOUND || iso_pi(sk)->conn) {
+	if (sk->sk_state != BT_BOUND || iso_pi(sk)->conn ||
+	    sock_flag(sk, SOCK_ZAPPED) || sk->sk_shutdown) {
 		err = -EBADFD;
 		goto unlock;
 	}
 
+	read_lock(&iso_sk_list.lock);
+	if (__iso_get_sock_listen_by_sid(&iso_pi(sk)->src, &iso_pi(sk)->dst,
+					 iso_pi(sk)->bc_sid))
+		err = -EADDRINUSE;
+	read_unlock(&iso_sk_list.lock);
+	if (err)
+		goto unlock;
+
 	/* Fail if the QoS was set for the other type */
 	if (!iso_qos_check_type(&iso_pi(sk)->qos, BT_ISO_QOS_BCAST)) {
 		err = -EINVAL;
@@ -1555,9 +1554,32 @@ static int iso_listen_bis(struct sock *sk)
 	}
 
 	err = iso_chan_add(conn, sk, NULL);
-	iso_conn_put(conn);
-	if (err)
+	if (err) {
+		iso_conn_put(conn);
+		hci_conn_drop(hcon);
 		goto unlock;
+	}
+
+	write_lock(&iso_sk_list.lock);
+	if (__iso_get_sock_listen_by_sid(&iso_pi(sk)->src, &iso_pi(sk)->dst,
+					 iso_pi(sk)->bc_sid)) {
+		write_unlock(&iso_sk_list.lock);
+		iso_conn_lock(conn);
+		conn->sk = NULL;
+		iso_conn_unlock(conn);
+		iso_pi(sk)->conn = NULL;
+		iso_conn_put(conn);
+		iso_conn_put(conn);
+		hci_conn_drop(hcon);
+		err = -EADDRINUSE;
+		goto unlock;
+	}
+	sk->sk_max_ack_backlog = backlog;
+	sk->sk_ack_backlog = 0;
+	sk->sk_state = BT_LISTEN;
+	write_unlock(&iso_sk_list.lock);
+
+	iso_conn_put(conn);
 
 unlock:
 	release_sock(sk);
@@ -1566,7 +1588,7 @@ unlock:
 	return err;
 }
 
-static int iso_listen_cis(struct sock *sk)
+static int iso_listen_cis(struct sock *sk, int backlog)
 {
 	int err = 0;
 
@@ -1578,9 +1600,16 @@ static int iso_listen_cis(struct sock *sk)
 
 	write_lock(&iso_sk_list.lock);
 
-	if (__iso_get_sock_listen_by_addr(&iso_pi(sk)->src, &iso_pi(sk)->dst))
+	if (__iso_get_sock_listen_by_addr(&iso_pi(sk)->src, &iso_pi(sk)->dst)) {
 		err = -EADDRINUSE;
+		goto unlock;
+	}
 
+	sk->sk_max_ack_backlog = backlog;
+	sk->sk_ack_backlog = 0;
+	sk->sk_state = BT_LISTEN;
+
+unlock:
 	write_unlock(&iso_sk_list.lock);
 
 	return err;
@@ -1596,7 +1625,8 @@ static int iso_sock_listen(struct socket *sock, int backlog)
 	sock_hold(sk);
 	lock_sock(sk);
 
-	if (sk->sk_state != BT_BOUND) {
+	if (sk->sk_state != BT_BOUND || sock_flag(sk, SOCK_ZAPPED) ||
+	    sk->sk_shutdown) {
 		err = -EBADFD;
 		goto done;
 	}
@@ -1607,24 +1637,17 @@ static int iso_sock_listen(struct socket *sock, int backlog)
 	}
 
 	if (!bacmp(&iso_pi(sk)->dst, BDADDR_ANY)) {
-		err = iso_listen_cis(sk);
+		err = iso_listen_cis(sk, backlog);
 	} else {
 		/* Drop sock lock to avoid potential
 		 * deadlock with the hdev lock.
 		 */
 		release_sock(sk);
-		err = iso_listen_bis(sk);
-		lock_sock(sk);
+		err = iso_listen_bis(sk, backlog);
+		sock_put(sk);
+		return err;
 	}
 
-	if (err)
-		goto done;
-
-	sk->sk_max_ack_backlog = backlog;
-	sk->sk_ack_backlog = 0;
-
-	sk->sk_state = BT_LISTEN;
-
 done:
 	release_sock(sk);
 	sock_put(sk);
-- 
2.43.0


