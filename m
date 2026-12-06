From: Bin Luo <luob87709@gmail.com>
To: David Heidelberg <david@ixit.cz>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: Krzysztof Kozlowski <krzk@kernel.org>, oe-linux-nfc@lists.linux.dev, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH net v3 0/3] nfc: fix LLCP, nfcsim, and digital teardown
 ordering races
Date: Sun, 06 Dec 2026 10:52:15 -0000
Message-ID: <20261206105215.479-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796554335; l=1719;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=YsdCZ3hhpSOhy5+ceXTqg60G+VSTyaQt8GrT3ZivwUg=;
 b=vuOsITPUaKi9puCREVaBlyYDD0ArwoUzT3oo20dQCws0sIocxE99CcQ/GrMLemngmgzXEXR8y
 32nA2AY79s2DZvAdQX+YbPkXyQVbVTpi7LfItSgvqw4WyQMs/MfWv9O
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


