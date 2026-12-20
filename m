From: Bryam Vargas <hexlabsecurity@proton.me>
Subject: [PATCH RFC net v6 00/10] net/iucv: serialize the HiperSockets
 receive path with the socket lock
Date: Sun, 20 Dec 2026 03:39:15 -0500
Message-Id: <20261220-b4-disp-d4e86ca3-v6-0-fdf21043a3b3@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMywrCMBBFf6XM2oEYY4huhX6AW3GRx62Oi1iSK
 kLpv5vq8tzLOTNVFEGlYzdTwVuqPHMDu+ko3n2+gSU1Jq203WqtOBhOUkdOBs5Gv2PsA5wbDjD
 KU9PGgkE+v+SFzv1p3TImuv6/+goPxGlt0rJ8AQFLVTeAAAAA
X-Change-ID: 20261220-b4-disp-d4e86ca3-e5be88f9e40a
To: Willem de Bruijn <willemb@google.com>, 
 Hidayath Khan <hidayath@linux.ibm.com>, 
 Alexandra Winter <wintera@linux.ibm.com>, 
 "David S. Miller" <davem@davemloft.net>, Paolo Abeni <pabeni@redhat.com>, 
 Jakub Kicinski <kuba@kernel.org>, Eric Dumazet <edumazet@kernel.org>
Cc: linux-kernel@vger.kernel.org, Nagamani PV <nagamani@linux.ibm.com>, 
 Thorsten Winkler <twinkler@linux.ibm.com>, Simon Horman <horms@kernel.org>, 
 linux-s390@vger.kernel.org, netdev@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797755956; l=12198;
 i=hexlabsecurity@proton.me; s=default; h=from:subject:message-id;
 bh=uxNy47KGTp3TGFcOa9bp6TXdKE362nQdCEacVwA4UUw=;
 b=OumOVed57DpAIPg4ceeRWeMH5KcQ4d75yzs0DPOKuPkb1be2HdKFx1VjjBO+GRh99eAh56o9O
 +0NcpeSHlOFBEEPMznoD6biiK0Bfi4h6zZhNACh8KUQfszEe8BH/7TG
X-Developer-Key: i=hexlabsecurity@proton.me; a=ed25519;
 pk=xw1AhCtQdvuoQc+bOQIYy9o8G++cp4/VniI2G/tc3G8=
X-Endpoint-Received: by B4 Relay for hexlabsecurity@proton.me/default with auth_id=893
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

v6 of stage 1 of the socket-locking rework [1]. It is v5 [2] with code
changes to 4/10, 8/10 and 9/10 after Hidayath's review of v5 [3][4].
The same ten patches, in the same order:

   1/10  a HiperSockets socket records that its SYN left; after that
         SO_MSGLIMIT fails, connect() sends no other SYN, and a
         SYN|ACK or SYN|FIN that answers no SYN is dropped
   2/10  iucv_send_ctrl() leaves sk_shutdown alone
   3/10  sendmsg() fails with -EPIPE when sending is shut down while
         it waits for the window
   4/10  recvmsg() under lock_sock()
   5/10  the frame dispatch and three state changes moved into
         functions of their own, no functional change
   6/10  the HiperSockets rx path under the socket lock: a control
         frame waits for the task that owns the socket
   7/10  closes the race between shutdown(SHUT_RD) and a frame in
         flight
   8/10  EOF, not -ENOTCONN, for a reader parked when the peer closes
   9/10  a frame that is reported as pending and then fails no longer
         leaves a socket that cannot send
  10/10  the socket forgets a SYN that the device reports
         unreachable, so connect() can send one again

1/10 to 3/10, 8/10 and 9/10 are fixes in their own right. 1/10 to 3/10
and 9/10 each apply to net without the rest; 3/10 is complete only on
top of 2/10. 8/10 is written on top of 6/10: its hunks are in functions
that 4/10 and 5/10 add. 5/10 moves code and is there for 6/10. 10/10
gives back a retry that 1/10 takes away: it needs 1/10 and, for a SYN
the device first reports as pending, 9/10. 10/10 stays last and on its
own, as in v5.

Still RFC: Hidayath named a classic IUCV test between two z/VM guests
as the condition for dropping the tag [3], since 4/10 changes code that
the z/VM transport shares.

Changes in v6:

- 4/10: the receive wait ends on an skb that its last look at the queue
  did not see, as __skb_wait_for_more_packets() does, not on a non-empty
  queue (Hidayath [4], AI review of v5 [5]). In v5, a blocking MSG_PEEK
  read looped in its wait without sleeping until a signal came, when its
  queue held only a zero-length skb it had already peeked and
  RCV_SHUTDOWN was lost
- 8/10: a reader that finds the socket no longer connected first reads
  an skb that came in since its last look, then returns EOF or
  -ENOTCONN (Hidayath [3]). v5 returned -ENOTCONN with that skb queued.
  The test is the one 4/10 now waits on, not "queue not empty", which
  would keep the MSG_PEEK read above looping forever once the socket is
  disconnected [6]. So the EOF test no longer looks at the receive
  queue; it still asks for backlog_skb_q and message_q to be empty
- 9/10: the two delayed error notifications wake a sender that waits
  for the pending count, as TX_NOTIFY_DELAYED_OK does (Hidayath [4], AI
  review of v5 [5]). The count goes down after the state change, not
  before it, so that a woken sender does not send behind the failed
  frame
- 1/10: the first paragraph of the commit message in Alexandra's words
  [7]; no code change
- 2/10: a Closes: tag for the AI review of v3 that pointed at the code
  2/10 fixes; no code change
- the commit messages of 4/10, 8/10 and 10/10 are shorter, and 10/10's
  now says that connect() waits "at least" until its timeout (notes of
  10/10). What 4/10 and 8/10 no longer say is below their ---. 9/10's
  now also says that the count-down wakes a sender and follows the
  state change
- Tested-by and Reviewed-by from Alexandra on 1/10 [7], and Tested-by
  from Hidayath [8] on every patch but 4/10, 8/10 and 9/10, whose code
  changed
- Hidayath's question whether a connect() that times out should forget
  its SYN [9]: no change, as Alexandra suggested [10]
- the other points of the AI review of v5 [5] are not changed, as
  Hidayath suggested [4]; two of them are under "Still open" below
- on net 9287b6bb221d; net/iucv, include/net/iucv and drivers/s390/net
  have not changed since v5's base

Hidayath ran v5 on a z/VM guest with two HiperSockets devices and on
two LPARs, each with and without the series [8]: no lost sk_shutdown
bit, no backwards read, no data after shutdown(SHUT_RD), EOF for every
parked reader, -EPIPE at once for a writer whose socket is shut down,
the SO_MSGLIMIT cases of 1/10 gone, and 10/10's retry working for a
user ID that does not exist. No KASAN report, and the only af_iucv
KCSAN pair left was the one on hs_dev, which 1/2 of [11] covers.
Alexandra tested the two SO_MSGLIMIT cases and reproduced the second
SYN after a non-blocking connect(), and saw all three go away with 1/10
[7]. For the seven patches whose code did not change, those runs tested
the code in v6. 4/10, 8/10 and 9/10 have not run on hardware as they
are in v6.

The three changes were tested on an s390x guest under QEMU TCG, two
vCPUs under -icount, with the real qeth and qdio drivers on an emulated
HiperSockets adapter, and an emulated z/VM CP for the IUCV transport.
The adapter and the CP are models, not the hardware: where they and the
hardware disagree, the hardware is the reference. Kernels: net, v5, v6,
and eight v6 kernels that each take out or change one piece of the
three changes. For each change, a test fails on v5 or on net and passes
on v6. Each of the eight kernels fails the test aimed at its piece, for
the reason given in the patch's notes. Some tests hold a race window
open with a delay added to the kernel, or stand in for a race with a
test kernel; the notes say which.

v6 also gives v5's result in the 53 default tests, the z/VM tests and
26 opt-in tests of v5, the failing ones included. KASAN, PROVE_LOCKING
and DEBUG_ATOMIC_SLEEP were on, and no KASAN, lockdep or atomic-sleep
report came up in any of the 52 boots. The logs do show recvmsg()'s
WARN_ON() for a frame counted past the message limit, on v5 and v6
alike, and on net the WARN_ON() in iucv_sock_destruct() from the
MSG_PEEK leak that 4/10 fixes. The tests and the logs are available to
the maintainers on request.

Not tested for v6:

- 9/10's wake shows only on a test kernel that makes the notification
  read the socket's state from before it connected. The real race needs
  the notification to stall between its state test and the count-down.
  The count-down itself runs on a real path, with no added delay
- on HiperSockets nothing in the series loses RCV_SHUTDOWN (by
  inspection), so for the MSG_PEEK cases of 4/10 and 8/10 a test kernel
  does not set the bit there. Over z/VM the bit is lost for real
- what 4/10 and 6/10 change when a peer sends past the message limit:
  recvmsg()'s WARN_ON() and -EFAULT now run under the socket lock, and
  6/10 limits the frames that wait in the backlog. No test here checks
  what either changes there: the tests that reach that WARN_ON() show
  only that v6 gives v5's result
- each test holds one order of its race, and KCSAN was not run on v6

Not in v6, as in v5 [2]: the rest of the iucv_send_ctrl() rewrite, the
window update only while connected, and the credit reset. Without them,
five of the 53 default tests fail, on v6 as on v5. shutdown(SHUT_WR)
with the send memory used up sends no SHT (two tests), and the
NETDEV_GOING_DOWN FIN does not go out. recvmsg() sends a window update
after the peer's FIN. A window update that finds no room leaves its
credit, so the SHT read next is counted past the window and hits
recvmsg()'s WARN_ON() and -EFAULT. 2/2 of the two net fixes from
28 Oct [11] covers the last two. That 2/2 and 4/10 touch the same lines
of recvmsg(), so whichever is applied second needs a rebase.

Still open, as in v5 unless marked:

- afiucv_hs_callback_txnotify() and the z/VM callbacks change sk_state
  without checking whether a task owns the socket, and so does
  afiucv_netdev_event(), whose fix Nagamani is holding for this series
  [12]. One effect, new in this list, from the AI review of v5 [5]: a
  waiting reader can still return EOF while a frame that passed the
  state test in afiucv_hs_callback_rx() is not queued yet, when the
  device goes down or a transmit fails in between. By inspection; net
  has the same window at the top of recvmsg()
- backlog_skb_q stays unbounded for a peer that ignores its window
- a listener with a full accept queue still leaks the child of the SYN
  it refuses, and leaks one when the SYN|ACK fails to go out (by
  inspection) [3][13]
- connect() tests sk_state before lock_sock() [14]; since 1/10, a
  HiperSockets socket that got connected in between sends no second SYN
- on a z/VM socket, iucv_sock_shutdown() and recvmsg() update
  sk_shutdown under lock_sock() while iucv_callback_shutdown() updates
  it under bh_lock_sock(), so either side can lose its bit.
  iucv_callback_rx() tests RCV_SHUTDOWN with no lock. 7/10 takes the
  spinlock on the HiperSockets branch only
- iucv_callback_connreq() answers a path request for a listener that
  close() is emptying, the race 6/10 closes for a HiperSockets SYN
- new in this list: __iucv_sock_wait() prepares its wait only once, so
  after a first wake-up it no longer sleeps. A connect() whose SYN
  fails is busy for most of its wait and comes back after its timeout,
  on net too (Hidayath's report [15]; notes of 10/10)
- new in this list: 4/10's wait wakes for EPOLLOUT too, while
  skb_recv_datagram() filtered for EPOLLIN and EPOLLERR: a cost the AI
  review of v5 [5] points at

Seen in net too, and not touched, as in v5: a HiperSockets recv() that
owes a window update while the send memory is full sets IUCV_DISCONN; a
z/VM sendmsg() that waits for send memory does not return when the peer
severs the path (by inspection); and afiucv_hs_send() passes
NET_XMIT_DROP through, so a send() or connect() whose frame the qdisc
dropped returns 1.

[1] https://lore.kernel.org/all/20260724222917.134769-1-hexlabsecurity@proton.me/
[2] https://lore.kernel.org/netdev/20261203-b4-disp-8029c32d-v5-0-0bce531e20d0@proton.me/
[3] https://lore.kernel.org/netdev/b2b5d697-8f1b-43a1-9a10-fc68f361c885@linux.ibm.com/
[4] https://lore.kernel.org/netdev/bf23b643-2e46-4b19-9709-d6a4704ca060@linux.ibm.com/
[5] https://lore.kernel.org/all/sashiko-outbox-250972@kernel.org/
[6] https://lore.kernel.org/netdev/20261219023536.3516158-1-hexlabsecurity@proton.me/
[7] https://lore.kernel.org/netdev/02be7607-a3f9-4f99-a1ee-85a000939ec4@linux.ibm.com/
[8] https://lore.kernel.org/netdev/859f6817-c7a5-414c-a394-62829c6666bc@linux.ibm.com/
[9] https://lore.kernel.org/netdev/ac73a755-45d0-4ad7-aff4-936aa730511b@linux.ibm.com/
[10] https://lore.kernel.org/netdev/572c7b2f-bed3-4391-aef5-ddbc9889340e@linux.ibm.com/
[11] https://lore.kernel.org/netdev/20261028-b4-disp-dd3e4ebb-v2-0-3747658d59bd@proton.me/
[12] https://lore.kernel.org/netdev/1d9d3cc1-24fb-40e0-a4c7-6fbfbcf4dc37@linux.ibm.com/
[13] https://lore.kernel.org/netdev/5f88daf4-cd8e-4464-b132-ac45be205121@linux.ibm.com/
[14] https://lore.kernel.org/all/sashiko-outbox-210383@kernel.org/
[15] https://lore.kernel.org/netdev/82691101-92d7-4838-b16e-2e41a83f65d0@linux.ibm.com/

---
Bryam Vargas (10):
      net/iucv: record that a HiperSockets socket sent its SYN
      net/iucv: do not clear SEND_SHUTDOWN to send a control frame
      net/iucv: fail sendmsg() with EPIPE once sending is shut down
      net/iucv: run recvmsg() under the socket lock
      net/iucv: factor out the HiperSockets frame dispatch and state changes
      net/iucv: serialize HiperSockets receive with the socket lock
      net/iucv: set RCV_SHUTDOWN under the socket spinlock
      net/iucv: return EOF to a reader parked when the peer closes
      net/iucv: decrement pendings when a pending frame's transmit fails
      net/iucv: forget a SYN that the device reports unreachable

 include/net/iucv/af_iucv.h |   8 +
 net/iucv/af_iucv.c         | 779 ++++++++++++++++++++++++++++++++++++++-------
 2 files changed, 669 insertions(+), 118 deletions(-)
---
base-commit: 9287b6bb221d039c444faf4176187fcbf09e8bf8
change-id: 20261220-b4-disp-d4e86ca3-e5be88f9e40a

Best regards,
--  
Bryam Vargas <hexlabsecurity@proton.me>

