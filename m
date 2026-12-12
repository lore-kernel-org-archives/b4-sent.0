From: Felix Marti <felixmarti@microsoft.com>
Subject: [PATCH net 0/4] net: mctp: i3c: fix locking deadlocks and
 device/bus teardown races
Date: Sat, 12 Dec 2026 10:32:34 +0100
Message-Id: <20261212-net-mctp-i3c-v1-0-f91e4d7962de@microsoft.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMwQrCMBBEf6XM2QU3Yi3+iniI66grGEuSilD67
 0Y9vmHem1GYnQX7bkbmy4s/UwNddbBbTFeKnxsjrEOvQYMkVnlYHcU3JlQOOxu2vcaIpoyZF3/
 /cge0J47/sUynO61+Q1iWD65JwkJ1AAAA
X-Change-ID: 20261212-net-mctp-i3c-e1e87c8561aa
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Frank Li <Frank.Li@nxp.com>, Leo Yang <leo.yang.sy0@gmail.com>, 
 linux-i3c@lists.infradead.org, Felix Marti <felixmarti@microsoft.com>, 
 Simon Horman <horms@kernel.org>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067956; l=3080;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=TPOpKHscWKv7ZaXsP1ujc3A1dPJ8yKidqad9Y1tAPuk=;
 b=8N3rtSLWPLtBpO9fA+BIZx99aqkqcc4Vk0KVR2sMWwPdlD2X1XdqLxV/fl7whl5Vx/62XnlN4
 MNp9VUfUTOOAYlYzlKWYwctInc1qNISFXSt+KDQ9svbJuuoINcfp2SI
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series fixes two AB-BA deadlocks and two device/bus lifecycle bugs
in drivers/net/mctp/mctp-i3c.c:

1. Protect mbus->devs with a per-bus devs_lock mutex (and publish mi
   onto mbus->devs only after mctp_i3c_setup() succeeds) so
   mctp_i3c_lookup() on tx_thread never contends on the global
   busdevs_lock held across unregister_netdev() ->
   kthread_stop(mbus->tx_thread).
2. In mctp_i3c_remove_device(), unlink mi->list under mbus->devs_lock
   and release mi->lock after synchronizing with any in-flight
   tx_thread transfer before calling i3c_device_disable_ibi() and
   i3c_device_free_ibi(), avoiding the mi->lock vs ibi->wq AB-BA
   deadlock while keeping mi->lock serialization in mctp_i3c_read().
3. Acquire busdevs_lock before reading i3cdev_get_drvdata(i3c) in
   mctp_i3c_remove() so a concurrent I3C_NOTIFY_BUS_REMOVE cannot free
   mi between the NULL check and mctp_i3c_remove_device().
4. Make mctp_i3c_bus_free() idempotent and invoke it when
   mctp_register_netdev() fails prior to ndo_uninit so tx_thread is
   stopped and mbus->list is unlinked from busdevs.

Note on cross-tree interaction (I3C maintainers Cc'd):
Patch 2 resolves the mctp-i3c mi->lock self-deadlock; a companion series
submitted to linux-i3c ("i3c: fix IBI slot/workqueue locking, Runtime PM
balance, and unregister races",
https://lore.kernel.org/r/20261212-i3c-core-v1-0-3a2b9a91ae74@microsoft.com) moves IBI workqueue draining outside
bus->lock and desc->ibi_lock in the I3C core so writer-fair rwsem
contention during DAA cannot stall IBI drain either.

Tooling disclosure (Documentation/process/generated-content.rst):
GitHub Copilot (Claude Opus 5.5) was prompted to audit OpenBMC AST2600
MCTP-over-I3C teardown paths, draft fixes and a loadable mock I3C
controller stress harness, and perform iterative cold code reviews; all
changes were reviewed and validated by the author.

Validation:
- Compile-tested (GCC W=1 per-commit bisect and Clang W=1) and tested
  against net/mctp KUnit tests (CONFIG_MCTP_TEST=y) on net/main.
- Pre-fix cross-bus transmit stall (patch 1) and bus register-rollback
  panic (patch 4) reproduced on an unpatched baseline, and post-fix
  verified across 5 rounds on an integration kernel combining our MCTP
  and I3C series under 2-SMP qemu-system-arm (-M ast2600-evb,
  CONFIG_PROVE_LOCKING=y; no physical I3C hardware attached).

Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
Felix Marti (4):
      net: mctp: i3c: protect per-bus device list with dedicated mutex
      net: mctp: i3c: release mi->lock before draining IBIs on removal
      net: mctp: i3c: serialize mctp_i3c_remove() against bus removal
      net: mctp: i3c: clean up bus resources when netdev register fails

 drivers/net/mctp/mctp-i3c.c | 75 ++++++++++++++++++++++++++-------------------
 1 file changed, 44 insertions(+), 31 deletions(-)
---
base-commit: 035e8551018552be3eb2fd78c886a0f09d24363e
change-id: 20261212-net-mctp-i3c-e1e87c8561aa

Best regards,
--  
Felix Marti <felixmarti@microsoft.com>

