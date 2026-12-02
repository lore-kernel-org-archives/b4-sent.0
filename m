From: Ishu Brar <patches@brar.si>
Subject: [PATCH RFC net-next 0/2] af_unix: Per-socket datagram queue length
Date: Wed, 02 Dec 2026 12:39:16 +0530
Message-Id: <20261202-af-unix-dgram-qlen-v1-0-043723f83d6d@brar.si>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBBEf6Xs2YVuoCJeBT/Aq/QQk027oqtNU
 gmU/rupXgbeMPMWSByFExybBSJ/JMlLK9CuATdaHRjFVwbTmj3VQBtwVinoh2ifOD1YkYiMOxD
 5zgWox3fkIOUnvcLlfNo65YzKJUP/H6T5dmeXNzWs6xfAXYTrhwAAAA==
X-Change-ID: 20261202-af-unix-dgram-qlen-1112c811d5cf
To: Richard Henderson <richard.henderson@linaro.org>, 
 Matt Turner <mattst88@gmail.com>, Magnus Lindholm <linmag7@gmail.com>, 
 Thomas Bogendoerfer <tsbogend@alpha.franken.de>, 
 "James E.J. Bottomley" <James.Bottomley@HansenPartnership.com>, 
 Helge Deller <deller@gmx.de>, "David S. Miller" <davem@davemloft.net>, 
 Andreas Larsson <andreas@gaisler.com>, Arnd Bergmann <arnd@arndb.de>, 
 Kuniyuki Iwashima <kuniyu@google.com>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-alpha@vger.kernel.org, linux-mips@vger.kernel.org, 
 linux-parisc@vger.kernel.org, sparclinux@vger.kernel.org, 
 linux-arch@vger.kernel.org, netdev@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Christian Brauner <brauner@kernel.org>, Ishu Brar <patches@brar.si>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796195361; l=2316;
 i=patches@brar.si; h=from:subject:message-id;
 bh=T2Shi8WtdEKHnazKETN3xw88HcDUcpx3vXP19Xhbriw=;
 b=S/pmxqj57+NVNC8tbOon4eSTomq3aPmq+YOnDfzNmtcSiZvP2FAJNAFu65u8RrLPFLBIjgNXP
 6wt8QLH45FpC8K4RjPC6WALj9mz70G6dAPef5iqiUnjGTN8c9hSEbHa
X-Developer-Key: i=patches@brar.si; a=ed25519;
 pk=Ds+E23E3ntzjPzuBDyVRkOouclcNI5k75R+N42yJtCk=
X-Endpoint-Received: by B4 Relay for patches@brar.si/default with auth_id=1189
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Datagram queue length of AF_UNIX socket is copied from
net.unix.max_dgram_qlen at creation, can't be changed later. journald's
/dev/log is created by PID 1 before sysctl.d runs, and kept across
journald restarts, so admin's value never reaches it, all syslog(3)
callers share one queue, systemd works around it with global sysctl bump
early in boot [1]. Lennart asked for socket option instead [1], it's
also KF.71 on UAPI group wishlist [2].

Patch 1 adds SO_MAX_DGRAM_QLEN for SOCK_DGRAM sockets, patch 2 adds
selftest. Tested in virtme-ng VM (x86_64, clang, PROVE_LOCKING), 6/6
pass, no lockdep reports, both wakeup cases fail when wake_up call is
removed.

Questions for this RFC:

1. Permission, going above netns sysctl needs CAP_NET_ADMIN in user ns
   owning netns, since sysctl can be set there after commit cec16052d5a7
   ("net: Enable max_dgram_qlen unix sysctl to be configurable by
   non-init user namespaces"). Or init_user_ns, like SO_RCVBUFFORCE?

2. Read-back, no getsockopt(), af_unix has no unix_getsockopt() yet, and
   sock_diag shows sk_max_ack_backlog only for listening sockets. Add
   one of them?

SO_RCVBUF is no alternative, AF_UNIX datagram sockets don't check
receiver's sk_rcvbuf.

AI was used to write selftest and edit this message

[1] https://github.com/systemd/systemd/issues/45144
[2] https://github.com/uapi-group/kernel-features

Signed-off-by: Ishu Brar <patches@brar.si>
---
Ishu Brar (2):
      af_unix: Add SO_MAX_DGRAM_QLEN for per-socket datagram queue length
      selftests: af_unix: Add test for SO_MAX_DGRAM_QLEN

 arch/alpha/include/uapi/asm/socket.h             |   2 +
 arch/mips/include/uapi/asm/socket.h              |   2 +
 arch/parisc/include/uapi/asm/socket.h            |   2 +
 arch/sparc/include/uapi/asm/socket.h             |   2 +
 include/uapi/asm-generic/socket.h                |   2 +
 net/unix/af_unix.c                               |  27 ++-
 tools/testing/selftests/net/af_unix/Makefile     |   1 +
 tools/testing/selftests/net/af_unix/dgram_qlen.c | 243 +++++++++++++++++++++++
 8 files changed, 280 insertions(+), 1 deletion(-)
---
base-commit: 0a837a30e55bbea2afb01cf0b3ec0c1d789a73ad
change-id: 20261202-af-unix-dgram-qlen-1112c811d5cf

Best regards,
--  
Ishu Brar <patches@brar.si>

