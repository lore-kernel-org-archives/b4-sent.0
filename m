From: "Bin Luo (University of Electronic Science and Technology of China)" <luob87709@gmail.com>
To: David Heidelberg <david@ixit.cz>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Simon Horman <horms@kernel.org>
Cc: Krzysztof Kozlowski <krzk@kernel.org>, oe-linux-nfc@lists.linux.dev, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH net v2 0/3] nfc: fix LLCP, nfcsim, and digital device
 teardown ordering
Date: Fri, 04 Dec 2026 14:06:56 +0800
Message-ID: <20261204060656.503-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796364416; l=1926;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=twPyy6AXrP9ZyzJcvw3Cc9XaEOo3O650le4VR5hAArg=;
 b=dVwY1CHX9Fjz70PiRKIWbTXuxfkU05xdrhpQqmX5q14jEoydHi34dCEhPEtTNFAjmFVCSVlJr
 dWVU/L0q/kGArY7FLKos2EeFYexi6iMJzsh527jpV8b9poaEseZf8FL
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes three teardown ordering issues across LLCP, nfcsim,
and the NFC Digital stack:

1. Patch 1/3 fixes local_cleanup() in net/nfc/llcp_core.c so work items
   and timers are shut down in producer-to-consumer order using
   disable_work_sync() and timer_shutdown_sync(), and purges tx_queue
   after tx_work is disabled so an skb put back via skb_queue_head() is
   not leaked.

2. Patch 2/3 completes commit 5e7b30d24a5b ("nfc: nfcsim: fix use after
   free during module unload") by marking dev->up = false, shutting
   down link_in, and disabling send_work/recv_work before calling
   nfc_digital_unregister_device(), fixing a KASAN slab-use-after-free
   write in digital_send_cmd_complete() triggered during nfcsim unload.

3. Patch 3/3 aligns nfc_digital_unregister_device() with
   nci_unregister_device() by calling nfc_unregister_rfkill() first,
   disabling poll_work/cmd_work/cmd_complete_work, draining cmd_queue
   while struct nfc_llcp_local is still registered, and calling
   nfc_remove_device() last.

Changes in v2:
- Resend via b4 web relay (v1 had broken diff lines from Gmail wrapping)
  and send all three teardown fixes together as a threaded series.

Tested in QEMU KVM (KASAN, LOCKDEP, DEBUG_OBJECTS_TIMERS,
DEBUG_OBJECTS_WORK) across 200 nfcsim load/unload cycles with 32
concurrent raw LLCP sockets and active LLCP traffic, and passed
tools/testing/selftests/nci/nci_dev (8/8).

Bin Luo (University of Electronic Science and Technology of China) (3):
  nfc: llcp: fix work and timer teardown order in local_cleanup()
  nfc: nfcsim: stop link and works before unregistering digital device
  nfc: digital: stop works and drain commands before nfc_remove_device()

 drivers/nfc/nfcsim.c   |  8 ++++----
 net/nfc/digital_core.c | 10 ++++++----
 net/nfc/llcp_core.c    | 12 ++++++------
 3 files changed, 16 insertions(+), 14 deletions(-)
-- 
2.43.0

