From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Subject: [PATCH net v3 0/4] vsock: account queued skbs to a memory cgroup
Date: Tue, 15 Dec 2026 00:35:59 +0700
Message-Id: <20261215-vsock-l2-v3-0-5baf349c006b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WMTQ6CMBBGr0Jm7ZjOlFR05T2MC6wDNAI1LWk0h
 LvbdEXi8vt5b4UowUmES7VCkOSi83MO+lCBHdq5F3TPnIEVG2IiTNHbF46MVhnuqCZrtUC+v4N
 07lNUN5hlgXsuBxcXH75Fn6hM/6ZESHjKtuahdMNkrv3UuvFo/VQkifeg3oGMCs+qYW6VSG30H
 ty27Qdcvmkj3gAAAA==
X-Change-ID: 20261211-vsock-l2-c062f141cc3e
To: Stefan Hajnoczi <stefanha@redhat.com>, 
 Stefano Garzarella <sgarzare@redhat.com>, 
 Bobby Eshleman <bobbyeshleman@meta.com>, 
 "Michael S. Tsirkin" <mst@redhat.com>, Jason Wang <jasowangio@gmail.com>, 
 =?utf-8?q?Eugenio_P=C3=A9rez?= <eperezma@redhat.com>, 
 Xuan Zhuo <xuanzhuo@linux.alibaba.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>
Cc: Claudio Imbrenda <imbrenda@linux.ibm.com>, Cindy Lu <lulu@redhat.com>, 
 virtualization@lists.linux.dev, kvm@vger.kernel.org, netdev@vger.kernel.org, 
 Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797269778; l=5558;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=QVTXWLYbfZmVVGQ91Jc2WwXqRx3yLydck/Rl3gFE5ww=;
 b=c/gBuXXm2BkUVtIC3MzSnS4/GcYUSaHNCqshjqhKyKksC79r21BQOd7cExhcXNp0cjysHoWNk
 hHkPL7mazryD6vdv2J0pRzxyMIbHWnpuW7k3cIFVGnrGCBJKJyMFW5Q
X-Developer-Key: i=thamrinjonathan@gmail.com; a=ed25519;
 pk=mr0q5PZVaUIrv8WvTxIfK7QVcAiRSYI8hOByBQL1ZRo=
X-Endpoint-Received: by B4 Relay for thamrinjonathan@gmail.com/20261102 with auth_id=1383
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vsock skbs built by the virtio transports and by vhost are allocated
with GFP_KERNEL, so data queued on a socket whose reader isn't reading
is not accounted to any memory cgroup. A socket's buffer can be raised
to 4 GiB - 1 without privilege, so a task can hold far more memory than
its memory.max allows.

Patch 1 accounts data skbs built by virtio_transport_alloc_skb() to the
sending task's memcg. Patch 2 charges the skb that receive queue
collapse builds to replace charged ones. Patch 3 makes the vhost TX
worker charge the device owner in kthread mode too, as it already does
in the default vhost_task mode. Patch 4, following Bobby's review of
v1, charges the skbs vhost_vsock_alloc_skb() builds for guest to host
data to the device owner, normally the VMM, and resets the connection
if that charge fails.

Only data packets (OP_RW) are charged, including empty ones, since
those are what can be queued. Control packets (credit update,
shutdown, reset, response) are never queued and never fail because a
memcg is full. Charging the receiving socket's memcg instead would need
vsock to tag sockets accepted by the loopback or vhost worker with a
memcg, so I left that as future work.

This was found with the help of Claude Code while reviewing the vsock
buffer size and credit handling, and confirmed with a reproducer on
v6.12.121 (KASAN build). The code is unchanged in current net.

Testing on net (7da4f133091d; the series also applies cleanly to
548a0565220f), KASAN build, memory.max = 256M unless noted:
- loopback reproducer: stopped by the memcg OOM killer at memory.max,
  and memory.current follows the queued data
- a test program that drives /dev/vhost-vsock as the guest: before the
  series 1 GiB is queued on the host socket with memory.current at
  2 MB. After it, memory.current holds at memory.max (255 of 256 MB),
  further data resets the connection, and the vhost worker is never
  OOM-killed. Same result with fork_owner disabled (before: 512 MB
  queued, memory.current 2 MB), with empty OP_RW packets (before: a
  global OOM), and with a debug change forcing 16 KB packets onto the
  order-0 fallback
- loopback with 4 MiB buffers and 256 byte packets, so that receive
  queue collapse runs: each connection keeps about 17 MiB charged and
  about 2.3 MiB in uncharged collapsed copies, and opening more of them
  in a 64 MiB memcg is stopped by the memcg OOM killer at the fourth
- tools/testing/vsock/vsock_test over loopback: 44/44 (test 33 only
  prints a G2H transport notice), no KASAN or WARN
- every patch builds with W=1, checkpatch.pl --strict is clean

The reproducers are available. I'm sending them to the vsock
maintainers privately.

Not covered: rx buffers the virtio guest driver posts from its refill
worker, and collapse done from the loopback or guest rx kworker, where
there is no task to charge. Using the receiving socket's sk_memcg there
would not help yet: mem_cgroup_sk_alloc() only tags sockets created in
a user task, so sockets accepted by the loopback or vhost worker have
none. Patch 2 explains why the uncharged copies stay bounded.

Two choices reviewers may want differently:
- When the vhost charge fails, the host application sees a reset from
  the peer (end of stream), not ENOBUFS as when a packet can't be
  queued. Reporting ENOBUFS would need a new flag through the common
  receive path.
- Patch 3 sets the active memcg in the vsock TX handler only. It could
  instead be done once in the vhost kthread worker for every vhost
  device. I kept it local to vsock, but can move it if you prefer.

An alternative fix would be to cap SO_VM_SOCKETS_BUFFER_SIZE and
SO_VM_SOCKETS_BUFFER_MAX_SIZE for callers without CAP_NET_ADMIN. That
could break users who raise vsock buffers for throughput, so I went
with accounting, but I can switch if you prefer the cap.

Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
Changes in v3:
- Charge by packet type (every OP_RW, including empty ones) instead of
  by payload size: a guest can queue empty data packets, which v2 left
  uncharged
- New patch 2: charge the skb built by receive queue collapse (Sashiko)
- New patch 3: charge the vhost TX worker's allocations to the owner in
  kthread mode (Sashiko)
- Patch 4: charge with __GFP_NORETRY under the vq mutex, with an
  order-0 fallback for linear skbs, and reset the connection when the
  charge fails instead of dropping the packet (Sashiko)
- Link to v2: https://lore.kernel.org/r/20261213-vsock-l2-v2-0-90822a0ee463@gmail.com

Changes in v2:
- Add patch 2, accounting vhost guest to host skbs (Bobby)
- Only charge skbs that carry payload, so control packets can't fail
  at the memcg limit (Sashiko)
- Link to v1: https://lore.kernel.org/r/20261211-vsock-l2-v1-1-762f8b038216@gmail.com

---
Jonathan Bastari Thamrin (4):
      vsock/virtio: account TX skbs to the sender’s memcg
      vsock/virtio: charge the skb built by receive queue collapse
      vhost/vsock: charge the TX worker's allocations to the owner in kthread mode
      vhost/vsock: account guest TX skbs to the device owner's memcg

 drivers/vhost/vsock.c                   | 93 ++++++++++++++++++++++++++++++---
 net/vmw_vsock/virtio_transport_common.c | 16 +++++-
 2 files changed, 101 insertions(+), 8 deletions(-)
---
base-commit: 7da4f133091d83bfe59d83ba2f82a313e3713bfd
change-id: 20261211-vsock-l2-c062f141cc3e

Best regards,
-- 
Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>

