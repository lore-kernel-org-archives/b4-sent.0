From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:45:59 +0200
Subject: [PATCH v2] Bluetooth: ISO: drain the accept queue of a socket in
 every state
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-24-v2-1-1878fd1112e8@akamai.com>
X-B4-Tracking: v=1; b=H4sIACYZNWsC/zWNywrCMBBFf6XM2khmKLW68j+ki2mc2FH6IKlFK
 fl3+8DlgXPPnSFKUIlwyWYIMmnUvluADhm4hruHGL0vDGSpQKLSDIZyQ2xPWKDNmR0s6hDE62f
 L3Kqd47t+ihvX7Wo0Gsc+fLefCVfvnzzvyQkNGo9ifV56YV9f+cUt69H1LVQppR8xmjM/qwAAA
 A==
X-Change-ID: 20261228-p-24-2a0716104aac
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>, 
 Iulia Tanasescu <iulia.tanasescu@nxp.com>
Cc: Luiz Augusto von Dentz <luiz.von.dentz@intel.com>, 
 linux-bluetooth@vger.kernel.org, Arad Cohen <arcohen@akamai.com>, 
 Pauli Virtanen <pav@iki.fi>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798641959; l=4007;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=ETmPURIAzWGGFCcCdY4mwjdapoSz9JaJb20Lwdh8G14=;
 b=w8FKhOLnwzeVjNLZbBBVx9Iss0AtscBVIhCUpS17xsJg4CN5mO/G9OE1+mkFlAnXIKcbZayWp
 akI+RGEzJS0ATDuRY2oxSRqY9g6PMeiMf63CsrXJNmeFosZUsCOwYzX
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A PA sync socket is moved to BT_LISTEN before the BIG sync is requested,
and BIS children are queued on it with only a raw parent pointer. The
socket can leave BT_LISTEN while children are still queued:

- If the PA sync is lost, iso_chan_del() moves it to BT_CLOSED.

- iso_sock_accept() moves it to BT_CONNECTED when bc_num_bis reaches 0.
  If a BIGInfo report with fewer BIS arrives after the BIG sync was
  requested, bc_num_bis is lowered, and this happens before all children
  are accepted.

__iso_sock_close() drains the accept queue only in BT_LISTEN. In the
other states the socket is freed while the children still point at it.
When the BIG is lost later, iso_chan_del() on a child uses the freed
parent:

  BUG: KASAN: slab-use-after-free in iso_chan_del+0x135/0x290

Drain the accept queue at the start of __iso_sock_close(), in every
state. For a socket without children this does nothing. The calls in
iso_sock_recvmsg() stay, because a child can not be accepted once the
socket has left BT_LISTEN. Correct the comment there.

Older stable trees need commit 296e7f3c5071 ("Bluetooth: ISO: set
BT_LISTEN before requesting a BIG sync") first. It adds
iso_sock_flush_accept_q().

Found with an AI-assisted code review. The fix and this message were
written with AI assistance. Both cases were reproduced with an emulated
controller on /dev/vhci, without changes to the kernel.

Fixes: fbdc4bc47268 ("Bluetooth: ISO: Use defer setup to separate PA sync and BIG sync")
Fixes: 0e6dfac5f2c4 ("Bluetooth: iso: Allow BIG re-sync")
Fixes: ce57442a3792 ("Bluetooth: ISO: fix leaking sk after socket release")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Tested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM) with an emulated
controller. v1 fixes only the first case: with the second one KASAN
still reports the use-after-free. With v2 both are clean.
A reproducer is available to the maintainers on request.

Changes in v2:
- drain in every state, not only in the default branch
- describe the second case
- correct the comment in iso_sock_recvmsg()
- Link to v1: https://patch.msgid.link/20261229-p-24-v1-1-f1e0f48feafb@akamai.com
---
 net/bluetooth/iso.c | 13 ++++++++-----
 1 file changed, 8 insertions(+), 5 deletions(-)

diff --git a/net/bluetooth/iso.c b/net/bluetooth/iso.c
index b77f62c395e9..d1578cd8908e 100644
--- a/net/bluetooth/iso.c
+++ b/net/bluetooth/iso.c
@@ -1018,8 +1018,6 @@ static void iso_sock_cleanup_listen(struct sock *parent)
 {
 	BT_DBG("parent %p", parent);
 
-	iso_sock_flush_accept_q(parent);
-
 	/* If listening socket has a hcon, properly disconnect it */
 	if (iso_pi(parent)->conn && iso_pi(parent)->conn->hcon) {
 		iso_sock_disconn(parent);
@@ -1097,6 +1095,12 @@ static void __iso_sock_close(struct sock *sk)
 {
 	BT_DBG("sk %p state %d socket %p", sk, sk->sk_state, sk->sk_socket);
 
+	/* Children that were not accepted yet only have a raw pointer to this
+	 * socket, so drain them in every state: a PA sync socket can leave
+	 * BT_LISTEN while BIS children are still queued on it.
+	 */
+	iso_sock_flush_accept_q(sk);
+
 	switch (sk->sk_state) {
 	case BT_LISTEN:
 		iso_sock_cleanup_listen(sk);
@@ -1986,9 +1990,8 @@ static int iso_sock_recvmsg(struct socket *sock, struct msghdr *msg,
 				if (err && sk->sk_state == BT_LISTEN) {
 					/* Discard any child socket that may
 					 * have been queued while the socket
-					 * was in BT_LISTEN, as the cleanup of
-					 * BT_CONNECT2 doesn't drain the
-					 * accept queue.
+					 * was in BT_LISTEN, as it can't be
+					 * accepted in BT_CONNECT2.
 					 */
 					iso_sock_flush_accept_q(sk);
 					sk->sk_state = BT_CONNECT2;

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-24-2a0716104aac

Best regards,
--  
Shahak Morag <smorag@akamai.com>

