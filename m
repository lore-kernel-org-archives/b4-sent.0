From: "Bin Luo (University of Electronic Science and Technology of China)" <luob87709@gmail.com>
To: David Heidelberg <david@ixit.cz>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: oe-linux-nfc@lists.linux.dev, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org
Subject: [PATCH net v2 0/2] nfc: rawsock: fix write-queue race and
 sk_destruct deadlock
Date: Fri, 04 Dec 2026 14:06:51 +0800
Message-ID: <20261204060651.488-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796364411; l=1488;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=CIiJW9Dnzgn73LiPtl6056KiAlqQBKY4t0jNkwVb73s=;
 b=NF7q7Sw+4IqgFMoqZ5yVxisCckhV7/zv6DF1QZ8syVryqS/WMUGlbY25ZzDX0efNJ0Ux7EoHq
 j3E2vPaZaigAy3DYX4hmDz7HE0HcY4lloUDEvZLdGweN1pxywYCg3rV
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two teardown issues in net/nfc/rawsock.c:

1. Patch 1/2 serializes SEND_SHUTDOWN updates/checks, sk_write_queue
   purging, and tx_work scheduling under sk->sk_write_queue.lock,
   closing the residual window left after commit d793458c45df ("nfc:
   rawsock: cancel tx_work before socket teardown") where an in-flight
   completion could re-queue tx_work during release, and guarding
   against NULL skb dereference in rawsock_tx_work().

2. Patch 2/2 moves nfc_deactivate_target() out of rawsock_destruct()
   into rawsock_release() (process context), preventing a 30-second
   self-deadlock on ndev->rx_wq when rawsock_data_exchange_complete()
   drops the final socket reference from nci_rx_work().

Changes in v2:
- Resend via b4 web relay (v1 had broken diff lines from Gmail wrapping)
  and send both dependent rawsock patches together as a threaded series.

Both patches were regression-tested in QEMU KVM with KASAN, LOCKDEP,
and DEBUG_OBJECTS enabled using virtual_ncidev across 3 x 200
iterations with zero timeouts or warnings, and passed
tools/testing/selftests/nci/nci_dev (8/8).

Bin Luo (University of Electronic Science and Technology of China) (2):
  nfc: rawsock: serialize SEND_SHUTDOWN and write queue teardown
  nfc: rawsock: move nfc_deactivate_target() to rawsock_release()

 net/nfc/rawsock.c | 54 +++++++++++++++++++++++++++++++++++-------------------
 1 file changed, 35 insertions(+), 19 deletions(-)
-- 
2.43.0

