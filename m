From: Bin Luo <luob87709@gmail.com>
To: David Heidelberg <david@ixit.cz>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: Krzysztof Kozlowski <krzk@kernel.org>, oe-linux-nfc@lists.linux.dev, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH net v4 0/3] nfc: fix LLCP, nfcsim, and digital teardown
 ordering races
Date: Mon, 07 Dec 2026 14:53:02 +0800
Message-ID: <20261207065302.474-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796626382; l=2233;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=cqgN63GJZVWiCp6Y8XFtRXEXykQBudkQucdml1qXEn8=;
 b=bmYbNOFTIsSgh/4BMKTaPbev6bg7qFiYfN/KUwT60FVhMrhd7M6mBPp7u1ie4imVITsn9MyIy
 9XXTIOFK98RCBLIaaSPO9XWb1jqqahtCEhySbgVSJ9j81xOPVggq3xs
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 3-patch series fixes teardown ordering use-after-free and
work/timer re-arming bugs across NFC LLCP, nfcsim, and the NFC Digital
core:

1. Patch 1 reorders local_cleanup() in net/nfc/llcp_core.c using
   disable_work_sync() and timer_shutdown_sync() in producer-to-consumer
   order and purges tx_queue after tx_work is disabled.
2. Patch 2 stops link_in and permanently disables send_work/recv_work in
   nfcsim_device_free() before nfc_digital_unregister_device() drains
   ddev->cmd_queue, keeps dev->up = false after unregister so in-flight
   commands are not silently dropped without cmd_cb(), and wakes
   nfcsim_link_recv_skb() on link->shutdown to prevent teardown stalls.
3. Patch 3 reorders nfc_digital_unregister_device() to stop works and
   drain cmd_queue (freeing orphaned cmd->req/cmd->resp skbs) before
   nfc_remove_device() tears down LLCP.

Changes in v4:
- Resend with 8bit transfer encoding; v3 was mangled by quoted-printable
  encoding ('==' turned into '=') causing NIPA apply failure. No code
  changes from v3.
- Discovery & testing note: found by static audit of teardown ordering;
  Patch 2 reproduced KASAN slab-use-after-free in
  digital_send_cmd_complete() live on unmodified v7.4-rc4 in QEMU KVM
  (nfcsim), and all 3 patches passed 200 active LLCP unload cycles plus
  nci_dev 8/8 with KASAN, LOCKDEP, and DEBUG_OBJECTS enabled.

Changes in v3:
- Address all Sashiko AI review comments: keep dev->up = false after
  nfc_digital_unregister_device() and wake nfcsim_link_recv_skb() on
  link->shutdown (Patch 2 Medium x2), free orphaned cmd->req and
  cmd->resp skbs in the digital drain loop (Patch 3 Medium), fix Fixes
  tags and commit descriptions (Low), and normalize From:/Signed-off-by:
  author metadata (Low).

Bin Luo (3):
  nfc: llcp: fix work and timer teardown order in local_cleanup()
  nfc: nfcsim: stop link and works before unregistering digital device
  nfc: digital: stop works and drain commands before nfc_remove_device()

 drivers/nfc/nfcsim.c   | 23 ++++++++++++-----------
 net/nfc/digital_core.c | 15 +++++++++++----
 net/nfc/llcp_core.c    | 12 ++++++------
 3 files changed, 29 insertions(+), 21 deletions(-)

-- 
2.43.0


