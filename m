From: Bin Luo <luob87709@gmail.com>
Date: Sat, 26 Dec 2026 19:40:48 +0800
Subject: [PATCH v2 0/2] nvmet-tcp: cancel pending TLS handshakes safely on
 teardown
To: Christoph Hellwig <hch@lst.de>, Sagi Grimberg <sagi@grimberg.me>, 
 Chaitanya Kulkarni <kch@nvidia.com>, Chuck Lever <cel@kernel.org>
Cc: Keith Busch <kbusch@kernel.org>, Hannes Reinecke <hare@suse.de>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>, linux-nvme@lists.infradead.org, 
 kernel-tls-handshake@lists.linux.dev, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Message-ID: <179828528297.375.18240648583500908070.nvmet-tcp-tls-teardown-v2-0@b4>
X-Mailer: b4 0.16.0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285282; l=1799;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=A4lEYiddFKW85c3XOE8bmWP42jF5eZO2xG4PUosobcU=;
 b=ztoepFTJ3yAsnbZBDtJ38FvBPXqbJzRKV4xMtvVOXCcjQcOkLKjMmAv0W0UFCMj4DtIEEM6uT
 p5kdrnBO+DbCKzBaalY7HCFuYiOinK4GYkQhNcGgm3z6/Ey70yhhJWn
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Queues waiting in NVMET_TCP_Q_TLS_HANDSHAKE hold an extra handshake kref
and an armed tls_handshake_tmo_work delayed work on nvmet_wq, without
nvmet_tcp_state_change() installed on their socket.  Disabling the port
and unloading nvmet_tcp leaves the handshake and delayed timeout work
active, causing a page fault in unloaded module memory when the timer
expires.

Patch 1 adds optional consumer module reference pinning to net/handshake
TLS upcalls so module text cannot be unmapped while tlshd is still
executing the completion callback.

Patch 2 fixes TLS handshake cancellation, kref/state handling,
nvmet_tcp_set_queue_sock() shutdown serialization, and queue drain in
nvmet_tcp_exit().

Changes since v1:
- Pin THIS_MODULE across the TLS handshake callback via net/handshake
  (Patch 1) to close the rmmod vs. nvmet_tcp_tls_handshake_done()
  module-text race.
- Replace the blocking mutex_lock() in the nvmet_tcp_exit() wait_event()
  condition with lockless list_empty_careful() and wake_up() under
  nvmet_tcp_queue_mutex.
- Hold lock_sock() in nvmet_tcp_set_queue_sock() and unify teardown
  through nvmet_tcp_schedule_release_queue() (removing the duplicate
  cancellation helper and preventing missed TCP_FIN_WAIT1 transitions).
- Guard nvmet_tcp_tls_key_lookup() against overwriting
  NVMET_TCP_Q_DISCONNECTING.

Bin Luo (2):
  net/handshake: pin consumer module across TLS handshake callbacks
  nvmet-tcp: cancel pending TLS handshakes on teardown

 drivers/nvme/target/tcp.c | 40 ++++++++++++++++++++++++++++-----
 include/net/handshake.h   |  3 +++
 net/handshake/handshake.h |  1 +
 net/handshake/request.c   |  6 +++++
 net/handshake/tlshd.c     | 47 ++++++++++++++++++++++++++++++++++-----
 5 files changed, 87 insertions(+), 10 deletions(-)


