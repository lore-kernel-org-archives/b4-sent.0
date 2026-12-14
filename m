From: Felix Marti <felixmarti@microsoft.com>
Subject: [PATCH net-next v3 0/2] net: mctp: undo mctp_add_dev() when netdev
 registration fails
Date: Mon, 14 Dec 2026 17:53:09 +0100
Message-Id: <20261214-net-mctp-core-v3-0-377c7b0b4c54@microsoft.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XNTQ6CMBAF4KuQWVtDp/y68h7GBZRBagIlbW0wh
 Ltb6saQuHyZ975ZwZJRZOGSrGDIK6v0FII4JSCHZnoQU13IgCkWHDmyiRwbpZuZ1IYY1kXFy7w
 peNtB2MyGerVE7wZ7daLFwf17sa/2SdLt3N4dlHXavONrz+PizxfPWcqErKuy6ts267vrqKTRV
 vfuLPUYfY+/gjgKGATEsq64EHmWZUdh27YPmtaedAwBAAA=
X-Change-ID: 20261212-net-mctp-core-2968175a61bd
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Andrew Stellman <bugs@stellman-greene.com>, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Felix Marti <felixmarti@microsoft.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797267191; l=2669;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=AU0PEnWOdFtSChYW7vBYxlda/KFOO9ShCKjxaAfMqeI=;
 b=A7sL4HUM9OXduJZu3rwEb3+3T0BhwgmpULj1h9NUWHKUhVXryuCTnbk1WDSMz7iUU9iPJ9pkD
 quuJj6Zx/PECui35Cb7OPZhxUcb+F7vKif1E76KIv+rLj597+XM03fM
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If register_netdevice() fails before the NETDEV_REGISTER notifiers run,
mctp_register_netdevice() leaves behind the mctp_dev and the netdev
reference that mctp_add_dev() took. Patch 1 releases them. Patch 2 adds
an mctp-device KUnit suite with a test that registers a duplicate name
to trigger the failure.

The leak was found by an AI-assisted code audit (GitHub Copilot), which
also drafted both patches. Sashiko had already reported the same leak
while reviewing an unrelated patch; patch 1 links to that report.

Testing, on net-next:
- MCTP KUnit on ARCH=um (KASAN) and on ARCH=arm (PROVE_LOCKING), both
  with NET_DEV_REFCNT_TRACKER: 96/96 pass.
- With patch 1 reverted, the new test fails on both architectures, with
  dev->mctp_ptr still set and a netdev refcount of 2 instead of 1.
  free_netdev() then also triggers a reference-tracker warning on both
  architectures.
- Both ARM runs report the existing RCU warning from
  mctp_test_dst_setup(), which is fixed separately.
- W=1 builds with GCC and Clang after each patch, plus x86_64
  allyesconfig and allmodconfig W=1 builds of net/mctp and
  drivers/net/mctp, and sparse on net/mctp: no diagnostics.

---
Changes in v3:
- Drop the test-side mctp_unregister() call for a missing rollback
  (Jeremy).
- Added Jeremy's Reviewed-by to patch 1.
- Rebased on current net-next.

Changes in v2:
- Rebased on net-next and retargeted there.
- Dropped v1 patches 1 and 2 (bound socket lookup). Andrew Stellman's
  46b964bceeb4 ("net: mctp: don't hold a zero-refcount socket in
  mctp_key_alloc()") fixes the refcount problem, and e03681c922da
  ("net: mctp: test route input with a zero-refcount socket") tests it.
- Test: moved to an mctp-device suite built into device.c; uses the
  init_net loopback name under RTNL; unregisters the duplicate if
  registration succeeds (Sashiko).
- Reworded the commit message, linked the earlier Sashiko report, and
  dropped Cc: stable.
- v2: https://lore.kernel.org/r/20261213-net-mctp-core-v2-0-227981335444@microsoft.com/
- v1: https://lore.kernel.org/r/20261212-net-mctp-core-v1-0-3c9878fbb4fd@microsoft.com/

---
Felix Marti (2):
      net: mctp: clean up mctp_dev when register_netdevice() fails
      net: mctp: test: add KUnit test for mctp_register_netdevice() rollback

 net/mctp/device.c           | 11 +++++++-
 net/mctp/test/device-test.c | 65 +++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 75 insertions(+), 1 deletion(-)
---
base-commit: 5522001ea087422dccd05018e1b7ec9dc1060cd7
change-id: 20261212-net-mctp-core-2968175a61bd

Best regards,
--  
Felix Marti <felixmarti@microsoft.com>

