From: Felix Marti <felixmarti@microsoft.com>
Subject: [PATCH net-next v2 0/2] net: mctp: undo mctp_add_dev() when netdev
 registration fails
Date: Sun, 13 Dec 2026 13:20:54 +0100
Message-Id: <20261213-net-mctp-core-v2-0-227981335444@microsoft.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3WNzQ6CMBCEX8Xs2TW0Kj+efA/DgS5bWRNa0laCI
 by7gGePk/nmmxkiB+EIt8MMgUeJ4t0a9PEA1DXuySjtmkFnOldaaXScsKc0IPnAqKu8VMW1yZV
 pYd0Mga1Mu+8BG+p4SlD/mvg2L6a06Ta2k5h8+OzXo9oXf15GhRmeqSqL0hpzse29Fwo+eptO5
 Huol2X5AvMXo4TKAAAA
X-Change-ID: 20261212-net-mctp-core-2968175a61bd
To: Jeremy Kerr <jk@codeconstruct.com.au>, 
 Matt Johnston <matt@codeconstruct.com.au>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Andrew Stellman <bugs@stellman-greene.com>, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Felix Marti <felixmarti@microsoft.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797164456; l=2791;
 i=felixmarti@microsoft.com; s=20261211; h=from:subject:message-id;
 bh=2JvCHmY1W4ZlRaqTOdVuqlCPO5dp6rRWzz5f7uLEexo=;
 b=3WZBWXpxmkT+WRDKXrdpKrzrk5bJHf7wsx7/T37Tg0TmRWLTu+mpMWUf0V72nShgEo8ie1Jyi
 ykxzK2jzXAKD5iROGD0vUjfqInyi1F5jLgFhCX+CE+deGlZcyNGCsha
X-Developer-Key: i=felixmarti@microsoft.com; a=ed25519;
 pk=hM3A8+GJsEIu770/9ZWbWxHKcxd9MHxxBWFymiHoSWg=
X-Endpoint-Received: by B4 Relay for felixmarti@microsoft.com/20261211 with auth_id=1850
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

If register_netdevice() fails before the NETDEV_REGISTER notifiers run,
mctp_register_netdevice() leaves behind the mctp_dev and the netdev
reference that mctp_add_dev() took. Patch 1 releases them. Patch 2 adds
an mctp-device KUnit suite with a test that registers a duplicate name
to trigger the failure.

This supersedes v1, which was posted for net and withdrawn (link
below).

The leak was found by an AI-assisted code audit (GitHub Copilot), which
also drafted both patches. Sashiko had already reported the same leak
while reviewing an unrelated patch; patch 1 links to that report.

Testing, on net-next:
- MCTP KUnit on ARCH=um (KASAN) and on ARCH=arm (PROVE_LOCKING), both
  with NET_DEV_REFCNT_TRACKER: 96/96 pass.
- With patch 1 reverted, the new test fails on both architectures, with
  dev->mctp_ptr still set and a netdev refcount of 2 instead of 1. No
  cleanup warning followed the new test on either architecture. Both
  ARM runs also reported an existing RCU lockdep warning in
  mctp_test_dst_setup(), from the route suite.
- W=1 builds with GCC and Clang after each patch, plus x86_64
  allyesconfig and allmodconfig W=1 builds of net/mctp and
  drivers/net/mctp: no warnings.

---
Changes in v2:
- Rebased on net-next and retargeted there.
- Dropped v1 patches 1 and 2 (bound socket lookup). Andrew Stellman's
  46b964bceeb4 ("net: mctp: don't hold a zero-refcount socket in
  mctp_key_alloc()") fixes the refcount problem, and e03681c922da
  ("net: mctp: test route input with a zero-refcount socket") tests it.
- Test changes:
  - Moved to a new mctp-device suite built into device.c.
  - Uses the init_net loopback name and holds RTNL across the name copy
    and mctp_register_netdevice(), so a rename or a namespace move
    cannot make it fail spuriously.
  - Releases any leftover state with mctp_unregister() before
    free_netdev().
  - Unregisters the duplicate if registration succeeds (Sashiko).
- Reworded the commit message:
  - The -EEXIST failure is reachable through the fixed names used by
    mctp-i2c, mctp-i3c and mctp-serial.
  - Links the earlier Sashiko report.
  - Drops Cc: stable.
- Link to v1: https://patch.msgid.link/20261212-net-mctp-core-v1-0-3c9878fbb4fd@microsoft.com

---
Felix Marti (2):
      net: mctp: clean up mctp_dev when register_netdevice() fails
      net: mctp: test: add KUnit test for mctp_register_netdevice() rollback

 net/mctp/device.c           | 11 +++++++-
 net/mctp/test/device-test.c | 67 +++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 77 insertions(+), 1 deletion(-)
---
base-commit: 5d3c93171e62a9892679b0c19d591533521a24bc
change-id: 20261212-net-mctp-core-2968175a61bd

Best regards,
--  
Felix Marti <felixmarti@microsoft.com>

