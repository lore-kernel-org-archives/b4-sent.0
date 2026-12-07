From: Bin Luo <luob87709@gmail.com>
To: David Heidelberg <david@ixit.cz>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: oe-linux-nfc@lists.linux.dev, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org
Subject: [PATCH net v4 0/2] nfc: rawsock: fix teardown races and
 destruct-time deactivation deadlock
Date: Mon, 07 Dec 2026 14:52:56 +0800
Message-ID: <20261207065256.457-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796626376; l=1946;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=DxKlSKCKZz3k9cKWGszBE/6SZprC1Mkokeu3j5oPHxc=;
 b=WCXjXjQUIg3UoupH9ie/sLUgehOEi8eXR8slaRUMpFJIHG82PQJTnpU41eWLVJBomH15GqYEV
 ShHnZv6vLIUCf9ywLxGJv9DbC2KsI1tFZb/so49xs6qUZ7g15IBXSmY
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 2-patch series fixes socket teardown races and a 30-second
ndev->rx_wq self-deadlock in net/nfc/rawsock.c:

1. Patch 1 serializes SEND_SHUTDOWN updates/checks, write-queue purging,
   and tx_work scheduling under sk->sk_write_queue.lock, and ensures
   sk->sk_err is written before purging so woken writers observe the NFC
   error rather than -EPIPE.
2. Patch 2 removes synchronous nfc_deactivate_target() from
   rawsock_destruct() (which deadlocks when called from ndev->rx_wq) and
   tracks tx_in_flight under sk_write_queue.lock so close() deactivates
   synchronously when idle or defers deactivation to a dedicated unbound
   rawsock_wq work item once the in-flight data exchange completes,
   preventing any race with driver completion handlers (e.g. pn533
   resp_q).

Changes in v4:
- Resend with 8bit transfer encoding; v3 was mangled by quoted-printable
  encoding ('==' turned into '=') causing NIPA apply failure. No code
  changes from v3.
- Discovery & testing note: found by static audit of teardown locking;
  Patch 2 reproduced the 30s ndev->rx_wq deadlock live on unmodified
  v7.4-rc4 in QEMU KVM (/dev/virtual_nci), and Patch 1/2 were verified
  with 600 deactivation cycles, 35 boundary checks, and nci_dev 8/8.

Changes in v3:
- Address all Sashiko AI review comments: defer deactivation until after
  in-flight driver completion finishes (Critical), set sk->sk_err via
  WRITE_ONCE() prior to write-queue purge (Medium), fix race 2 commit
  description and Fixes tag to 23b7869c0fd0 (Low), and normalize
  From:/Signed-off-by: author metadata (Low).

Bin Luo (2):
  nfc: rawsock: serialize SEND_SHUTDOWN and write queue teardown
  nfc: rawsock: avoid synchronous target deactivation in
    rawsock_destruct()

 net/nfc/nfc.h     |   3 ++
 net/nfc/rawsock.c | 115 ++++++++++++++++++++++++++++++++++++----------
 2 files changed, 95 insertions(+), 23 deletions(-)

-- 
2.43.0


