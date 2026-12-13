From: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
Subject: [PATCH net v2 0/2] vsock: account queued skbs to a memory cgroup
Date: Sun, 13 Dec 2026 10:06:21 +0700
Message-Id: <20261213-vsock-l2-v2-0-90822a0ee463@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2XMSw6CMBAG4KuQWVvTGUwlrryHYYF1gInQkpY0G
 tK723Tr8n/kOyByEI5waw4InCSKdyXQqQE7D25iJa+SgTQZJESVordvtZCy2tCIF7S2ZSj3LfA
 on0o9wPEOfSlnibsP38onrNO/lFChuhate+q2IzT3aR1kOVu/Qp9z/gGI/NOwpQAAAA==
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
Cc: virtualization@lists.linux.dev, kvm@vger.kernel.org, 
 netdev@vger.kernel.org, 
 Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797131191; l=3230;
 i=thamrinjonathan@gmail.com; s=20261102; h=from:subject:message-id;
 bh=XcGSdgzE8Gt6MJRrrZVWAwYeQqBhfH3z1EKErKmRPxA=;
 b=IH0PetBus6bZxqiXFpDd8+kXIugOdHQ1CcWlpx06WkxOn/MJEf5HuUnBnXlPqLa7YgloJJojU
 hLEseEzjlu7CvLrbwzEwSPUCiSPcefGH85Kq/U83BZUNpkZPaUaJjvu
X-Developer-Key: i=thamrinjonathan@gmail.com; a=ed25519;
 pk=mr0q5PZVaUIrv8WvTxIfK7QVcAiRSYI8hOByBQL1ZRo=
X-Endpoint-Received: by B4 Relay for thamrinjonathan@gmail.com/20261102 with auth_id=1383
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

vsock skbs built by the virtio transports and by vhost are allocated
with GFP_KERNEL, so data queued on a socket whose reader isn't reading
is not accounted to any memory cgroup. A socket's buffer can be raised
to 4 GiB - 1 without privilege, so a task can hold far more memory than
its memory.max allows.

Patch 1 accounts skbs built by virtio_transport_alloc_skb() to the
sending task's memcg. Patch 2, following Bobby's review of v1, does the
same for the skbs vhost_vsock_alloc_skb() builds for guest to host
traffic, which charges them to the vhost device owner, normally the
VMM. Both only charge skbs that carry payload, so control packets
(credit update, shutdown, reset, response) never fail because a memcg
is full. Charging the receiving socket's memcg instead would need
sk_memcg support in vsock, so I left that as future work.

This was found with the help of Claude Code while reviewing the vsock
buffer size and credit handling, and confirmed with a reproducer on
v6.12.121 (KASAN build). The code is unchanged in current net.

Testing on net (7da4f133091d), KASAN build (v1 of patch 1 was also
tested on v6.12.121):
- patch 1: the loopback reproducer is stopped by the memcg OOM killer
  at memory.max, and memory.current follows the queued data
- patch 2: a test program that drives /dev/vhost-vsock as the guest
  shows the same before the patch and is stopped by the memcg OOM
  killer at memory.max after it
- tools/testing/vsock/vsock_test over loopback on net with both
  patches: 44/44 (test 33 only prints a G2H transport notice), no
  KASAN or WARN
- checkpatch.pl --strict is clean

The reproducers are available. I'm sending them to the vsock
maintainers privately.

Not covered: rx buffers the virtio guest driver posts from its refill
worker, where there is no task to charge. Also not covered:
virtio_transport_collapse_rx_queue() copies queued data into new skbs
allocated with GFP_KERNEL. The uncharged part is bounded by what stays
charged in the queue, so it is an undercount rather than a way around
the limit. I left it for a follow-up.

An alternative fix would be to cap SO_VM_SOCKETS_BUFFER_SIZE and
SO_VM_SOCKETS_BUFFER_MAX_SIZE for callers without CAP_NET_ADMIN. That
could break users who raise vsock buffers for throughput, so I went
with accounting, but I can switch if you prefer the cap.

Signed-off-by: Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>
---
Changes in v2:
- Add patch 2, accounting vhost guest to host skbs (Bobby)
- Only charge skbs that carry payload, so control packets can't fail
  at the memcg limit (Sashiko)
- Link to v1: https://lore.kernel.org/r/20261211-vsock-l2-v1-1-762f8b038216@gmail.com

---
Jonathan Bastari Thamrin (2):
      vsock/virtio: account TX skbs to the sender’s memcg
      vhost/vsock: account guest TX skbs to the device owner's memcg

 drivers/vhost/vsock.c                   | 7 +++++--
 net/vmw_vsock/virtio_transport_common.c | 6 +++++-
 2 files changed, 10 insertions(+), 3 deletions(-)
---
base-commit: 7da4f133091d83bfe59d83ba2f82a313e3713bfd
change-id: 20261211-vsock-l2-c062f141cc3e

Best regards,
-- 
Jonathan Bastari Thamrin <thamrinjonathan@gmail.com>

