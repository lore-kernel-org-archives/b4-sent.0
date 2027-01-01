From: Bryam Vargas <hexlabsecurity@proton.me>
Date: Fri, 01 Jan 2027 01:17:10 -0500
Subject: [PATCH net] net/smc: recheck a connection after the failover's
 wait for a send slot
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-b4-disp-c8aa3180-v1-1-1888b6accfc1@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQqDMBAAvyJ77kI2UZR+pfQQk42uh1SyWgri3
 5vW4wzMHKBchBXuzQGF36LyyhXo1kCYfZ4YJVYGa2xvyBCOLUbRFcPgvaPBoE1tdJ0jSsFCzdb
 CST7/5QMyb/C8pO7jwmH7zeA8v+Lgyct5AAAA
X-Change-ID: 20270101-b4-disp-c8aa3180-2f4d35311fc2
To: Mahanta Jambigi <mjambigi@linux.ibm.com>, 
 Willem de Bruijn <willemb@google.com>, 
 "D. Wythe" <alibuda@linux.alibaba.com>, Jakub Kicinski <kuba@kernel.org>, 
 Sidraya Jayagond <sidraya@linux.ibm.com>, 
 Eric Dumazet <edumazet@kernel.org>, "David S. Miller" <davem@davemloft.net>, 
 Paolo Abeni <pabeni@redhat.com>, Dust Li <dust.li@linux.alibaba.com>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Tony Lu <tonylu@linux.alibaba.com>, Simon Horman <horms@kernel.org>, 
 linux-rdma@vger.kernel.org, Wen Gu <guwen@linux.alibaba.com>, 
 Hidayath Khan <hidayath@linux.ibm.com>, Wenjia Zhang <wenjia@linux.ibm.com>, 
 linux-s390@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798784230; l=12177;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=asTqrPiksUMUAoT8+RnrkZw4hkbQAluGyiorhathFf0=;
 b=P3HEtj/jeSAJ8e62lOxj1o4DkHSvWlV8faRL94aYyjGD+Uy8+ZNB/URNMfgi+5x8DpZt6KAYT
 QZBKquVY71vCZmoRxz4hRPyn3u2t8Nn1ahir90X/tBAINaiYBNF6lgj
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In a link failover, smc_switch_conns() drops conns_lock and waits up to 10
seconds for a send slot on the new link, holding only a socket reference.
The connection can be freed during that wait, or killed just after it. The
switch can then move a link reference or a connection count that the
connection no longer owns. That can put the old link twice and leave the
new link with a hold that nothing drops, or make the new link lose its last
reference while the switch uses it. The switch can also read a freed send
buffer descriptor, and post a validation CDC that completes after the
socket is freed.

Set conn->freed and conn->killed under send_lock, and check the connection
again under conns_lock and send_lock before the move. If it has left the
link group, move only its link reference. If conn->freed is set too, move
nothing. If the connection is freed or killed but still in the link group,
move it without switching its cursors or sending anything.

Fixes: c6f02ebeea3a ("net/smc: switch connections to alternate link")
Cc: stable@vger.kernel.org
Signed-off-by: Bryam Vargas <hexlabsecurity@proton.me>
---
Tested on a v7.4-rc5 KASAN kernel in an x86 KVM guest, with net/smc from
net 32e1a480465c built as a module and Soft-RoCE (rxe) on veth between
two network namespaces. Test hooks in the module pause the failover
right before or right after smc_cdc_get_free_slot(), while a close(), an
abort or a failover validation (smc_cdc_msg_validate()) runs on the
connection. The peer does not send that validation: a hook calls
smc_cdc_msg_validate() on the server. Each test in the list below ran
on net and with the patch.

- Freed and out of the link group: on net, the old link ends with a
  connection count of -1 and one reference short. The new link ends with
  a count of 1 and a reference that no connection owns. After a hook
  terminates that link group, the new link's RDMA device still shows 3
  links: the client's 2 and the new link. With the patch, the counts are
  0 and the device shows 2.
- Moved to the new link by a validation, killed by that validation's
  abort, then freed, with no other connection on that link: on net, the
  switch puts the link's last reference. refcount_t warns "addition on
  0; use-after-free", KASAN reports a slab-use-after-free in
  smc_wr_tx_put_slot(), and the kernel oopses there. With the patch, the
  link keeps its own reference and nothing is reported.
- Freed, and its sndbuf descriptor freed too (a vmalloc sndbuf that a
  hook marked is_reg_err). Before the free, a hook failed the completion
  of the connection's last CDC, so that the cursor catch-up in
  smc_switch_cursor() runs. On net, KASAN reports a slab-use-after-free
  in smc_switch_conns(). No report with the patch.
- Killed, still in the link group, with a hook pausing the kill before
  it unregisters the connection: on net, the switch posts a validation
  CDC after smc_conn_kill() has waited for the pending CDCs. With the
  patch, nothing is posted and smc_switch_conns() returns the new link.
  The result is the same when smc_cdc_msg_validate() moved the
  connection first and its abort did the kill.
- Killed while on the old link, and out of the link group: on net, the
  old link's connection count ends one too low and the new link's count
  ends one too high. With the patch, the counts balance.
- Killed and out of the link group, with a hook holding back the
  completion of the switch's CDC until the socket is freed: on net,
  KASAN reports a slab-use-after-free in smc_cdc_tx_handler(). With the
  patch, no CDC is posted and nothing is reported.
- Moved by a validation and still live: the switch moves it and posts
  its CDC, on net and with the patch. Since commit a8817b06b348
  ("net/smc: update link references in smc_cdc_msg_validate()"), the
  connection owns its reference and count on the link it was moved to,
  so the second move is balanced.

Eleven more builds each had one piece of the patch taken out: a check, a
slot put, the reference move or its hold, conns_lock, or one of the
send_lock sections. Every one of them failed its test. With the patch,
lockdep ran on a plain failover and on five of the close and kill tests,
and was quiet in all of them.

A live connection is switched as on net, but now with conns_lock held
for reading around the move and the post. The store to conn->killed is a
WRITE_ONCE() because smc_cdc_get_free_slot() and other paths read it
without send_lock; conn->freed keeps the plain store it has on net.

What changes for the peer: it now gets no validation CDC for a
connection killed between the check in smc_cdc_get_free_slot() and the
new check. On net, that CDC makes the peer abort its side if the peer
missed at least the last two CDCs that completed on this side without an
error. Below, a peer is "N CDCs behind" if it missed the last N of these
CDCs. A CDC that completed with an error does not count, because it does
not raise the sequence number in the validation CDC. In a test (this
side is the server, the peer is the client), a hook in the peer's
smc_cdc_rx_handler() dropped the last two CDCs before the failover. On
net, the peer's socket got ECONNABORTED right after the failover. With
the patch, it saw no error for 41 s, and got ECONNABORTED when a hook
terminated this side's link group. With only the last CDC dropped, the
peer did not abort on net either. A peer in sync was watched for 40 s:
its socket showed no event on net (where the validation CDC arrived) or
with the patch.

When the connection is on a working link, the abort from smc_conn_kill()
still reaches the peer. In the test where a validation had moved the
connection first, a peer in sync saw that abort on net and with the
patch. When the connection is still on the old link, no abort is sent.
(In the code: the link is already inactive, so the send returns
-ENOLINK.) In that case, a peer that is two or more CDCs behind now
keeps its connection, and nothing tells the peer that it missed CDCs. In
the code, the peer gets no SMC message about it until one of the two
link groups ends, this side's or the peer's. If this side's link group
ends while one of its links can still send, the peer is told at once
that the group ended. If none can, the peer finds out by itself. In the
code, a failed send takes its link down, and so does a TEST_LINK with no
answer: a link sends one after 30 s (the default) with no rx, and waits
2 s for the answer. The times in the last test below fit the TEST_LINK,
and the peer's application sent nothing there. The TEST_LINK itself was
not recorded. Not run when none of this side's links can send: a peer
that is behind, and a peer whose send fails.

If the killed connection was the only one in its link group, nothing is
scheduled to free that group. In a test, the group's free work was
pending before the connection was made, and the connection cancelled it.
The work was not pending after the kill, after the close() or 5 s later.
(In the code: smc_conn_free() does not schedule the free work, because
smc_conn_kill() already took the connection out of the group.) On net,
the result was the same. But there, a peer that is two or more CDCs
behind has already aborted, if it got the validation CDC. Read in the
code, not run: this side's group stays until something else ends it. For
example, its last link fails, the peer ends its own link group, or a
later connection in the group is freed, which schedules the free work
again.

In the tests, a hook queues the connection's abort work, which kills it.
How a connection is killed without a hook was read in the code, not run.
It is killed when its link group ends, or by its abort work. Only a
failover validation from the peer queues that work.
smc_cdc_msg_validate() first moves the connection to the link that the
validation came in on, if that link is usable. So when the link group
stays, a connection is killed while still on the old link only if the
validation came in on the old link, or on a link that is not usable.

If a connection is killed before smc_cdc_get_free_slot() checks
conn->killed, the slot request still fails and the switch exits through
err_out, as on net. err_out also takes the new link down. A test with
one connection gave the same result on net and with the patch. This
side's link group lost both links and was terminated. The peer, which
was in sync, got no SMC message about it. The peer had two links, with
the connection on the first. In the code, no message but the TEST_LINK
goes over the second link after its setup. The peer removed that link
32.5 s (net) and 32.4 s (patch) after it came up. The peer found no
other link to switch to (its two links were on one device and port) and
terminated its link group. The peer's socket got ECONNABORTED at that
moment, and had shown no event before that.
---
 net/smc/smc_core.c | 42 ++++++++++++++++++++++++++++++++++++------
 1 file changed, 36 insertions(+), 6 deletions(-)

diff --git a/net/smc/smc_core.c b/net/smc/smc_core.c
index b204c5e1ff70..690e5a5d68c2 100644
--- a/net/smc/smc_core.c
+++ b/net/smc/smc_core.c
@@ -1117,6 +1117,7 @@ void smc_switch_link_and_count(struct smc_connection *conn,
 struct smc_link *smc_switch_conns(struct smc_link_group *lgr,
 				  struct smc_link *from_lnk, bool is_dev_err)
 {
+	struct smc_wr_tx_pend_priv *priv;
 	struct smc_link *to_lnk = NULL;
 	struct smc_cdc_tx_pend *pend;
 	struct smc_connection *conn;
@@ -1171,11 +1172,34 @@ struct smc_link *smc_switch_conns(struct smc_link_group *lgr,
 		/* pre-fetch buffer outside of send_lock, might sleep */
 		rc = smc_cdc_get_free_slot(conn, to_lnk, &wr_buf, NULL, &pend);
 		if (!rc) {
-			/* avoid race with smcr_tx_sndbuf_nonempty() */
-			spin_lock_bh(&conn->send_lock);
-			smc_switch_link_and_count(conn, to_lnk);
-			rc = smc_switch_cursor(smc, pend, wr_buf);
-			spin_unlock_bh(&conn->send_lock);
+			priv = (struct smc_wr_tx_pend_priv *)pend;
+			/* smc_conn_free() and smc_conn_kill() can run before
+			 * conns_lock is taken again. Both set their flag under
+			 * send_lock and unregister under conns_lock. send_lock
+			 * also avoids the race with smcr_tx_sndbuf_nonempty().
+			 */
+			read_lock_bh(&lgr->conns_lock);
+			spin_lock(&conn->send_lock);
+			if (!conn->alert_token_local) {
+				/* unregistered: move only the link reference;
+				 * smc_conn_free() puts it if conn->freed is set
+				 */
+				if (!conn->freed) {
+					smcr_link_put(conn->lnk);
+					conn->lnk = to_lnk;
+					smcr_link_hold(conn->lnk);
+				}
+				smc_wr_tx_put_slot(to_lnk, priv);
+			} else if (conn->freed || conn->killed) {
+				/* like the closed states above, send nothing */
+				smc_switch_link_and_count(conn, to_lnk);
+				smc_wr_tx_put_slot(to_lnk, priv);
+			} else {
+				smc_switch_link_and_count(conn, to_lnk);
+				rc = smc_switch_cursor(smc, pend, wr_buf);
+			}
+			spin_unlock(&conn->send_lock);
+			read_unlock_bh(&lgr->conns_lock);
 		}
 		sock_put(&smc->sk);
 		if (rc)
@@ -1286,7 +1310,10 @@ void smc_conn_free(struct smc_connection *conn)
 		return;
 
 	spin_lock_bh(&smc->sk.sk_lock.slock);
+	/* smc_switch_conns() checks conn->freed under send_lock */
+	spin_lock(&conn->send_lock);
 	conn->freed = 1;
+	spin_unlock(&conn->send_lock);
 	spin_unlock_bh(&smc->sk.sk_lock.slock);
 	if (!smc_conn_lgr_valid(conn))
 		/* Connection has already unregistered from
@@ -1558,7 +1585,10 @@ static void smc_conn_kill(struct smc_connection *conn)
 		conn->local_tx_ctrl.conn_state_flags.peer_conn_abort = 1;
 	else
 		smc_close_abort(conn);
-	conn->killed = 1;
+	/* smc_switch_conns() checks conn->killed under send_lock */
+	spin_lock_bh(&conn->send_lock);
+	WRITE_ONCE(conn->killed, 1);
+	spin_unlock_bh(&conn->send_lock);
 	smc->sk.sk_err = ECONNABORTED;
 	smc_sk_wake_ups(smc);
 	if (conn->lgr->is_smcd) {

---
base-commit: 32e1a480465c3651c2afcf064910df15726ba5c6
change-id: 20270101-b4-disp-c8aa3180-2f4d35311fc2

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

