From: Yu Gao <SuperSkidder@qq.com>
Subject: [PATCH net v4 0/3] net: lapb: fix lock cycles between LAPB and
 lapbeth
Date: Sun, 06 Dec 2026 17:48:50 -0800
Message-Id: <20261206-lapb-unlock-v4-v4-0-f439202955d6@qq.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMQQrCMBBFr1Jm7UAMoaJXEReZyWijNS2ZtAild
 zfR5Xv8/zZQyVEULt0GWdaocUoV3KEDHnx6CMZQGayx/dGaHkc/Ey5pnPiFq0PH5nQ2HIg5QD3
 NWe7x8wteIUmB21/qQk/h0lJtRl4FKfvEQ1Nvr0Uy7PsXFMN+SZAAAAA=
X-Change-ID: 20261206-lapb-unlock-v4-4c0790cdbccd
To: netdev@vger.kernel.org, Martin Schiller <ms@dev.tdt.de>
Cc: Eric Dumazet <edumazet@kernel.org>, Hillf Danton <hdanton@sina.com>, 
 Simon Horman <horms@kernel.org>, Xie He <xie.he.0141@gmail.com>, 
 linux-doc@vger.kernel.org, 
 syzbot+059a2795ad4cff2a2695@syzkaller.appspotmail.com, 
 Jakub Kicinski <kuba@kernel.org>, linux-x25@vger.kernel.org, 
 "David S. Miller" <davem@davemloft.net>, 
 syzbot+8328573e4d0514392471@syzkaller.appspotmail.com, 
 Shuah Khan <skhan@linuxfoundation.org>, Jonathan Corbet <corbet@lwn.net>, 
 Andrew Lunn <andrew+netdev@lunn.ch>, Randy Dunlap <rdunlap@infradead.org>, 
 Willem de Bruijn <willemb@google.com>, Paolo Abeni <pabeni@redhat.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796608131; l=2488;
 i=SuperSkidder@qq.com; s=20261125; h=from:subject:message-id;
 bh=LHTP9GiEN0gK3t8wEk/xLGkm1H31HmV8EqohTUucOF0=;
 b=agbUPKsbRlq7saKQTr6aC/kePFUdaZMd0MxkgGAvdUYYxvq+f2MhXEhktvD9uC4Xipk6vKzMe
 DZOWH0u6KlJCtQzPv4aobbRtfrF2xF82u7SB/1mKDhPSmHScUTYMOdn
X-Developer-Key: i=SuperSkidder@qq.com; a=ed25519;
 pk=HtDU+fHDhp/b7yb+opRFNaSEtNxybJRlJ2dM9BnxMwU=
X-Endpoint-Received: by B4 Relay for SuperSkidder@qq.com/20261125 with auth_id=1634
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

syzbot reports two lock cycles between LAPB and lapbeth. LAPB calls
the driver's transmit callback with lapb->lock held, and a lapbeth
device on a tunnel that routes back into a lapbeth device re-enters
LAPB from there.

Patch 1 stops lapb_unregister() from holding lapb_list_lock while it
waits, patch 2 bounds lapbeth's receive queue, and patch 3 passes
lapbeth's frames to the driver from a work item, without lapb->lock.

Tested in an arm64 VM with lockdep and KASAN, and with PREEMPT_RT
and KCSAN: the two syzbot reproducers, an X.25 call over two lapbeth
devices, ifup/ifdown under traffic, a lapbeth device looped back
through a gretap/MPLS route, and a SABM/DISC flood.

v4:
- send from a BH work item in LAPB instead of lapbeth's NAPI poll
  (Sashiko)
- defer only for lapbeth; hdlc_x25 cannot re-enter LAPB and is called
  as before (Sashiko)
- bound rx_queue where the indications are queued: refuse data frames,
  merge link state indications (Sashiko)
- Link to v3: https://lore.kernel.org/all/20261202-lapb-unlock-v3-v3-0-65b6ce65141b@qq.com/

v3:
- cap the TX FIFO and limit each drain (Sashiko, Martin)
- add patch 2: lapbeth's rx_queue has no limit; with only patch 3
  applied, a SABM/DISC flood grew slab by about 200 MB in 150 s
- fix the schedule_tx() wording and document the new API (Sashiko)
- add __releases() to the lapb_tx_unlock() prototype (Sashiko)
- Link to v2: https://lore.kernel.org/all/tencent_3E0B7A77095DABF2713232EE51F7A334BF07@qq.com/
  (patches: https://lore.kernel.org/all/tencent_BFB53B9AEE4AF90B99337798FB43DACAC506@qq.com/)

v2:
- fix the lock order in LAPB instead of lapbeth (Willem)
- Link to v1: https://lore.kernel.org/all/tencent_AD34C10B65771ADD86725F3221EE31778507@qq.com/

---
Yu Gao (3):
      net: lapb: drop lapb_list_lock before waiting for users
      net: lapbether: bound the receive queue
      net: lapb: don't transmit lapbeth frames under lapb->lock

 Documentation/networking/lapb-module.rst | 22 ++++++--
 drivers/net/wan/lapbether.c              | 64 +++++++++++++++++++----
 include/linux/lapb.h                     |  6 +++
 include/net/lapb.h                       |  9 ++++
 net/lapb/lapb_iface.c                    | 89 ++++++++++++++++++++++++++++----
 5 files changed, 167 insertions(+), 23 deletions(-)
---
base-commit: 8d7fe9885c62fc9a95bf55d9db244d9672a8aadc
change-id: 20261206-lapb-unlock-v4-4c0790cdbccd

Best regards,
--  
Yu Gao <SuperSkidder@qq.com>

