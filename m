From: Felix Marti <felixmarti@microsoft.com>
Subject: [PATCH 0/4] i3c: fix IBI slot/workqueue locking, Runtime PM
 balance, and unregister races
Date: Sat, 12 Dec 2026 10:31:44 +0100
Message-Id: <20261212-i3c-core-v1-0-3a2b9a91ae74@microsoft.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQ5AMBCF4avIrDXRIYqriAXtlLFAWkTSuLti+
 SX/ewE8OSYPTRLA0cme1yVCpgnoqV9GEmyiATMsJUoUnGuhV0fC2KIyqFRdDBXEfHNk+fqu2u6
 3P4aZ9P7u4b4fM48gC2wAAAA=
X-Change-ID: 20261212-i3c-core-df48d27794b8
To: Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Frank Li <Frank.Li@nxp.com>
Cc: Boris Brezillon <bbrezillon@kernel.org>, 
 Zbigniew Lukwinski <zbigniew.lukwinski@linux.intel.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, linux-i3c@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 Felix Marti <felixmarti@microsoft.com>, stable+noautosel@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797067906; l=3344;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=erdd6wmCUMYrKZvFI0IIFAYotoiH80DKD2f6dq80tU8=;
 b=Ci1CRnv2MP7aaPWsK/2rIx9xdlkbOR/lr46/ZnNkt1d3haOv9rESwSE8VjDF0FCkdt1S2FgCo
 b27ERg8MAIsBzwXRD0o8ihvJ2HImYuzdDdlgRgPSxJBNISjgIEnPKGu
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series targets i3c/next (carrying Fixes tags paired with
stable+noautosel given the core IBI slot refactoring in patch 1) and
fixes IBI slot lifetime, Runtime PM accounting, lockdep / deadlock
inversions across IBI workqueue draining and DAA reattachment, and
controller unregistration races in the I3C core:

1. Pre-allocate core IBI work items on struct i3c_device_ibi_info so
   i3c_master_queue_ibi() copies the bounded IBI payload under
   rcu_read_lock() + ibi->queue_lock and recycles the controller slot
   synchronously before returning, defer kfree(ibi) via kfree_rcu(), and
   set dev->ibi->enabled = true under queue_lock prior to ->enable_ibi()
   so legitimate early IBIs are not dropped.
2. Balance !i3c_bus_rpm_ibi_allowed() Runtime PM references across
   forced IBI teardown, failed duplicate-PID DAA IBI restore, and
   repeated enable/disable calls.
3. Drain and destroy per-device IBI workqueues outside bus->lock and
   desc->ibi_lock across disable_ibi(), free_ibi(), and failed
   enable_ibi() rollback, and transfer olddev->ibi (preserving its
   ordered workqueue) directly to newdev across duplicate-PID DAA
   reattachment (deferring cleanup to reap_ibi_work outside bus->lock if
   controller re-request fails).
4. Hold dev->ibi_mutex across tearing down any leaked IBI and clearing
   dev->desc under i3c_bus_maintenance_lock() during controller
   unregistration, and guard dev->desc == NULL in i3c_device_get_info()
   and i3c_device_get_supported_xfer_mode().

Note on cross-tree interaction (MCTP maintainers Cc'd):
A companion series for netdev ("net: mctp: i3c: fix locking deadlocks
and device/bus teardown races") resolves the driver-side mi->lock vs IBI
drain deadlock in drivers/net/mctp/mctp-i3c.c.

Tooling disclosure (Documentation/process/generated-content.rst):
GitHub Copilot (Claude Opus 5.5) was prompted to audit I3C core IBI/DAA
locking and controller unbind paths, draft fixes and a loadable mock
i3c_master_controller stress harness, and perform iterative cold code
reviews; all changes were reviewed and validated by the author.

Validation:
- Compile-tested (GCC W=1 per-commit bisect and Clang W=1) across
  drivers/i3c/ on i3c/next.
- Pre-fix i3c_generic_ibi_free_pool() WARN_ON and lockdep
  (wq_completion) -> &i3cbus->lock -> &dev->ibi_lock splat reproduced (1
  run), and post-fix verified across 5 rounds on an integration kernel
  under 2-SMP qemu-system-arm (-M ast2600-evb, CONFIG_PROVE_LOCKING=y;
  no physical I3C hardware attached).

Signed-off-by: Felix Marti <felixmarti@microsoft.com>
---
Felix Marti (4):
      i3c: master: decouple IBI work items from controller slot pools
      i3c: fix Runtime PM refcount imbalances across IBI lifecycle
      i3c: drain IBI workqueues outside bus.lock and ibi_lock
      i3c: serialize dev->desc clear and free leaked IBIs on unregister

 drivers/i3c/device.c       | 149 ++++++++++++++++--
 drivers/i3c/internals.h    |   5 +-
 drivers/i3c/master.c       | 372 +++++++++++++++++++++++++++++----------------
 include/linux/i3c/master.h |  51 +++++--
 4 files changed, 414 insertions(+), 163 deletions(-)
---
base-commit: 7e0cef0dcbe0c561f09e8bbb950617ac36fb7dcb
change-id: 20261212-i3c-core-df48d27794b8

Best regards,
--  
Felix Marti <felixmarti@microsoft.com>

