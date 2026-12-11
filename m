From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 17:58:15 +0000
Subject: [PATCH 6.1.y] netlink: reset skb headers before unicast and
 multicast filtering
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-netlink-filter-61-v1-1-fa758a05c754@certik.com>
X-B4-Tracking: v=1; b=H4sIALY5HGsC/2WNzQ7CIBCEX6XZs1uFkKb6KqYHfrZ2lYABNJqm7
 y7o0eN8mflmhUyJKcOpWyHRkzPHUIPYdWAXHS6E7GoGeZCDkEJgoOI53HBmXyjhINAcR6ftqKR
 RCurunmjm19d5hqEX/RumH84PcyVbmq8Vjc6EJulgl4YyBVdi9Nj4/u8Htu0DDqrHYa4AAAA=
X-Change-ID: 20261211-netlink-filter-61-b98dac842b44
To: stable@vger.kernel.org
Cc: Kyle Zeng <kylebot@openai.com>, Paolo Abeni <pabeni@redhat.com>, 
 netdev@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797011894; l=2877;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=1D8WExLMLiMETFDhyiGTQCBHqmgR9Fo3p4awIpmCg6g=;
 b=Cm9bAEwcCrhxFZfusXjqgxly0QhLQqiMUn43aPb5yZ6C+X3u7yVcJXLVeZDpkLNCMMDCsIHUK
 oBuG8vDPoAPDAWZJoQ222H73Pe22yQXxs/Wm/tCiM6PMEKdTsRrPXzR
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Kyle Zeng <kylebot@openai.com>

commit 8bf659bd54e1f00e34cf5244b1d289c506fa47c0 upstream.

Socket filters can use SKF_NET_OFF and SKF_LL_OFF to read relative to
an skb's network and MAC headers. Netlink producers may reserve
headroom without resetting those headers, allowing a receiving socket's
filter to read data before the initialized message.

For example, IWPM HELLO replies are allocated with dev_alloc_skb(),
which reserves NET_SKB_PAD bytes. An unprivileged NETLINK_RDMA user can
attach a classic socket filter and disclose this headroom through the
length of the delivered reply. The resets in netlink_dump() do not help
because IWPM sends a separately allocated skb through netlink_unicast().

Reset both headers before running the receiver's filter in unicast and
broadcast delivery, as is already done for dump skbs. This also covers
other netlink producers that reserve headroom without changing their
allocation or message-building code.

Fixes: b1153f29ee07 ("netlink: make socket filters work on netlink")
Assisted-by: LLM
Signed-off-by: Kyle Zeng <kylebot@openai.com>
Link: https://patch.msgid.link/20261006224232.50724-1-kylebot@openai.com
Signed-off-by: Paolo Abeni <pabeni@redhat.com>
[ adapted to 6.1.y: retain the older filter context ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Only the surrounding context differs in 6.1.y; the added lines are
upstream's.

Tested on v6.1.194: x86_64 W=1 build of net/netlink/af_netlink.o, base
vs patched, no diagnostics. Under QEMU/KVM a classic socket filter that
loads SKF_NET_OFF and SKF_LL_OFF blocks user netlink unicast and
multicast delivery on the base kernel and lets both through on the
patched one. The uevent filtering kselftest passes on both.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 net/netlink/af_netlink.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/net/netlink/af_netlink.c b/net/netlink/af_netlink.c
index 578997a3bc3f..1afa58e06f2c 100644
--- a/net/netlink/af_netlink.c
+++ b/net/netlink/af_netlink.c
@@ -1343,6 +1343,8 @@ int netlink_unicast(struct sock *ssk, struct sk_buff *skb,
 	if (netlink_is_kernel(sk))
 		return netlink_unicast_kernel(sk, skb, ssk);
 
+	skb_reset_network_header(skb);
+	skb_reset_mac_header(skb);
 	if (sk_filter(sk, skb)) {
 		err = skb->len;
 		kfree_skb(skb);
@@ -1468,6 +1470,8 @@ static void do_one_broadcast(struct sock *sk,
 			p->delivery_failure = 1;
 		goto out;
 	}
+	skb_reset_network_header(p->skb2);
+	skb_reset_mac_header(p->skb2);
 	if (sk_filter(sk, p->skb2)) {
 		kfree_skb(p->skb2);
 		p->skb2 = NULL;

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-netlink-filter-61-b98dac842b44

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

