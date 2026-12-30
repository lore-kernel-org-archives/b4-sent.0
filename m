From: Zeng Wenzheng <zengwenzheng@ncti-gba.cn>
Date: Thu, 31 Dec 2026 01:49:01 +0800
Subject: [PATCH net] net: bridge: use RTM_NEWLINK for VLAN membership
 notifications
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-bridge-vlan-notify-v1-1-f6ec739fe2cd@ncti-gba.cn>
X-B4-Tracking: v=1; b=H4sIAAxENWsC/yWMQQrCMBBFr1JmbaBJQMWriItJMrEjOpUkFqX07
 k50+R7/vxUqFaYKp2GFQgtXnkXB7gaIE8qVDCdlcKPbW+etCYWT2uWOYmRunD8m2YMPGTEd/Qh
 6fBbK/P5FzyDU4PKX9RVuFFvP9VnASppDiVNXD2SBbfsCNkmReZIAAAA=
X-Change-ID: 20261231-bridge-vlan-notify-d173bfaad830
To: idosch@nvidia.com, razor@blackwall.org, netdev@vger.kernel.org
Cc: horms@kernel.org, teel4res@gmail.com, pabeni@redhat.com, 
 kuba@kernel.org, davem@davemloft.net, edumazet@kernel.org, 
 bridge@lists.linux.dev, willemb@google.com
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798652943; l=2119;
 i=zengwenzheng@ncti-gba.cn; s=nctigba01; h=from:subject:message-id;
 bh=rb0+zZ3A2Ex5CYqXM3xU9I9VyyzMt8Q8tQU9jM+Z2sw=;
 b=hmUXw7duUF4DMGXLPal65j1sBgHwDqMu+I/AkVfLy9vwoK2m0lDHgR4C+YbySBzj+QFCzzpbc
 8JC34AW8zq5BPp49qcavOPxYf6IZO21uw805E7Ylrh7hkc72xRHxYe6
X-Developer-Key: i=zengwenzheng@ncti-gba.cn; a=ed25519;
 pk=mzZOBwIIcXrlIx91GE+d+0VlVsFSE6X9j6CF09cRh+8=
X-Endpoint-Received: by B4 Relay for zengwenzheng@ncti-gba.cn/nctigba01 with auth_id=2044
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Cheng Yongkang reported that adding a VLAN with RTM_NEWVLAN sends
RTM_SETLINK to RTNLGRP_LINK listeners. Removing it with RTM_DELVLAN
sends RTM_DELLINK even though the port is still present. Both events
also lack IFLA_PROTINFO because br_fill_ifinfo() only includes it
for RTM_NEWLINK on a port.

br_vlan_rtm_process_one() maps the VLAN command to a link operation
for br_process_vlan_info() and reuses it as the notification type.
Keep the mapping for the operation, but notify listeners with
RTM_NEWLINK, as br_setlink() and br_dellink() already do.

The report described a multi-agent workflow and QEMU testing.
To reproduce, attach a dummy port to a bridge, listen on RTMGRP_LINK
and add and remove VLAN 123 on the port using the VLAN API.
On x86_64 and arm64 QEMU guests, both operations now emit one
RTM_NEWLINK with IFLA_PROTINFO. Repeating the add emits no event.
The legacy link API still behaves the same. The test used a standalone
rtnetlink client, without kernel instrumentation or error injection.
Kernel selftests were not run.

Developed with assistance from OpenAI Codex.

Fixes: f26b296585dc ("net: bridge: vlan: add new rtm message support")
Reported-by: Cheng Yongkang <teel4res@gmail.com>
Closes: https://lore.kernel.org/r/20261022091618.3651826-1-teel4res@gmail.com/
Signed-off-by: Zeng Wenzheng <zengwenzheng@ncti-gba.cn>
---
net: bridge: use RTM_NEWLINK for VLAN membership notifications
---
 net/bridge/br_vlan.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/bridge/br_vlan.c b/net/bridge/br_vlan.c
index f88b8c0d4da0..ecc8854d7baa 100644
--- a/net/bridge/br_vlan.c
+++ b/net/bridge/br_vlan.c
@@ -2295,7 +2295,7 @@ static int br_vlan_rtm_process_one(struct net_device *dev,
 
 		/* notify first if anything changed */
 		if (changed)
-			br_ifinfo_notify(cmdmap, br, p);
+			br_ifinfo_notify(RTM_NEWLINK, br, p);
 
 		if (err)
 			return err;

---
base-commit: 6fd6541e74a6a6b6e5d5683230fd2df8d6eefaff
change-id: 20261231-bridge-vlan-notify-d173bfaad830

Best regards,
--  
Zeng Wenzheng <zengwenzheng@ncti-gba.cn>

