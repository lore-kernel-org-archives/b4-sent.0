From: SefFox <seffox@proton.me>
Date: Sun, 27 Dec 2026 14:58:25 +0000
Subject: [PATCH net] net: openvswitch: keep room for the packet when an
 upcall dumps actions
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-ovs-upcall-room-v1-1-3e57c2fa7125@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBAFf6W8swtmkRb8FfGQxk1dqUnJtkUo/
 XdTPc7AzAaTomK4NhuKrGqaUwV3ahCePg1C+qgMPnPrmDvKq9EyBT+OVHJ+U+9i60PnWOIFtZq
 KRP38jjckmXH/S1v6l4T5eGHfv4qEq/h4AAAA
X-Change-ID: 20261227-ovs-upcall-room-b1f6ac712ef4
To: Aaron Conole <aconole@ovn.org>, Eelco Chaudron <echaudron@ovn.org>, 
 Ilya Maximets <i.maximets@ovn.org>, "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Willem de Bruijn <willemb@google.com>, 
 Simon Horman <horms@kernel.org>
Cc: netdev@vger.kernel.org, dev@openvswitch.org, stable@vger.kernel.org, 
 SefFox <seffox@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798383505; l=5972;
 i=seffox@proton.me; s=default; h=from:subject:message-id;
 bh=XZ3alvg6B842ZjgeP26XpSdcXk6ZRrJdVw/HwrPfAbI=;
 b=HWom6nz9wpi4kj0VAgFC/wMFktVbzPzAE+FvWBwkDYjIuNaC0xzk1hiHJ5we0NsXOxH3PqdW9
 +/O779EIrffBGeHWJOMnTEXLq6fIiG69JASkfCnR2lXUjXeySFt9+nN
X-Developer-Key: i=seffox@proton.me; a=ed25519;
 pk=UgrPrsQGu+/rBqLSwu1sgae0F51f2LCJdUg8i+bqCP4=
X-Endpoint-Received: by B4 Relay for seffox@proton.me/default with auth_id=2010
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

queue_userspace_packet() reserves room for OVS_PACKET_ATTR_ACTIONS based
on acts_origlen, the length of the actions as userspace sent them. The
kernel writes them back from its own parsed form, which can be longer.

nla_put() only checks the total tailroom, so the extra bytes are taken
from the room of the attributes that follow. The packet is the last of
them, and skb_zerocopy() then runs into skb_over_panic(). Configuring a
datapath takes CAP_NET_ADMIN in the user namespace that owns the network
namespace.

Trimmed, from a 7.3.9 distro kernel:

 skbuff: skb_over_panic: len:4708 put:1500 tail:0x1264 end:0xec0 dev:<NULL>
 kernel BUG at net/core/skbuff.c:214!
 Call Trace:
  skb_zerocopy+0x642/0x690
  queue_userspace_packet+0x5e7/0x6a0 [openvswitch]
  ovs_dp_upcall+0xa2/0x280 [openvswitch]
  do_execute_actions+0x915/0x1ce0 [openvswitch]
  ovs_execute_actions+0x56/0x130 [openvswitch]
  ovs_packet_cmd_execute+0x2f3/0x330 [openvswitch]
 Kernel panic - not syncing: Fatal exception in interrupt

Leave the actions out when the rest of the message would no longer fit,
so that userspace still gets the upcall with the complete packet. The
kernel already omits them when writing them fails. ovs-vswitchd treats
the attribute as optional and falls back to its own copy of the actions.

The bug was found by reviewing the code with an AI assistant, which also
wrote the fix and this changelog. Tested in a VM with KASAN, including
the openvswitch selftests.

Fixes: 494bea39f320 ("openvswitch: fix skb_panic due to the incorrect actions attrlen")
Cc: stable@vger.kernel.org
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: SefFox <seffox@proton.me>
---
Hi,

Claude (an AI) found this bug and wrote the patch. I'd sent it hunting
through network code that doesn't get read much.

What goes wrong, as I understand it from reading the reproducer and
Claude's report: when openvswitch passes a packet up to userspace, it
sizes the message from the action list you sent it. But the kernel
writes that list back out itself, and it can come out longer. Then
there's no room left for the packet, skb_put() hits a BUG() and the
whole machine goes down. A normal user can do it if they're allowed to
make user namespaces.

What the patch does, in my own words: it checks there's still room for
the packet. If there isn't, it throws away the action list but not the
packet, because if we threw away the packet we'd lose data. So it can't
crash the kernel any more.

What I did myself: I read the patch line by line. I asked if you could
do this from inside a container (some of them, yes). And I ran it on my
own PC (7.3.9, a distro kernel) and it died, twice. The testing on
mainline (902b6b938e50), in a VM with and without the patch, was
Claude's, and the patch fixes it there.

I'm not a kernel developer. If you ask me something I don't know I'll
ask Claude, and I'll say so.

A reproducer exists. I'm sending it to the openvswitch maintainers in a
separate private mail.

Seth (SefFox) and Cloudy (the Claude)

P.S. I was playing Minecraft while it found this.
---
 net/openvswitch/datapath.c | 34 +++++++++++++++++++++++++++-------
 1 file changed, 27 insertions(+), 7 deletions(-)

diff --git a/net/openvswitch/datapath.c b/net/openvswitch/datapath.c
index b2a0b09fd..931760878 100644
--- a/net/openvswitch/datapath.c
+++ b/net/openvswitch/datapath.c
@@ -411,14 +411,30 @@ static int queue_gso_packets(struct datapath *dp, struct sk_buff *skb,
 	return err;
 }
 
+/* Size of the attributes that are added after OVS_PACKET_ATTR_ACTIONS. */
+static size_t upcall_tail_size(const struct dp_upcall_info *upcall_info,
+			       unsigned int hdrlen, bool truncated)
+{
+	size_t size = nla_total_size(hdrlen) /* OVS_PACKET_ATTR_PACKET */
+		+ nla_total_size(sizeof(u64)); /* OVS_PACKET_ATTR_HASH */
+
+	/* OVS_PACKET_ATTR_LEN */
+	if (truncated)
+		size += nla_total_size(sizeof(unsigned int));
+
+	/* OVS_PACKET_ATTR_MRU */
+	if (upcall_info->mru)
+		size += nla_total_size(sizeof(upcall_info->mru));
+
+	return size;
+}
+
 static size_t upcall_msg_size(const struct dp_upcall_info *upcall_info,
 			      unsigned int hdrlen, int actions_attrlen)
 {
 	size_t size = NLMSG_ALIGN(sizeof(struct ovs_header))
-		+ nla_total_size(hdrlen) /* OVS_PACKET_ATTR_PACKET */
 		+ nla_total_size(ovs_key_attr_size()) /* OVS_PACKET_ATTR_KEY */
-		+ nla_total_size(sizeof(unsigned int)) /* OVS_PACKET_ATTR_LEN */
-		+ nla_total_size(sizeof(u64)); /* OVS_PACKET_ATTR_HASH */
+		+ upcall_tail_size(upcall_info, hdrlen, true);
 
 	/* OVS_PACKET_ATTR_USERDATA */
 	if (upcall_info->userdata)
@@ -432,10 +448,6 @@ static size_t upcall_msg_size(const struct dp_upcall_info *upcall_info,
 	if (upcall_info->actions_len)
 		size += nla_total_size(actions_attrlen);
 
-	/* OVS_PACKET_ATTR_MRU */
-	if (upcall_info->mru)
-		size += nla_total_size(sizeof(upcall_info->mru));
-
 	return size;
 }
 
@@ -544,6 +556,9 @@ static int queue_userspace_packet(struct datapath *dp, struct sk_buff *skb,
 	}
 
 	if (upcall_info->actions_len) {
+		size_t tail_size = upcall_tail_size(upcall_info, hlen,
+						    skb_len < skb->len);
+
 		nla = nla_nest_start_noflag(user_skb, OVS_PACKET_ATTR_ACTIONS);
 		if (!nla) {
 			err = -EMSGSIZE;
@@ -552,6 +567,11 @@ static int queue_userspace_packet(struct datapath *dp, struct sk_buff *skb,
 		err = ovs_nla_put_actions(upcall_info->actions,
 					  upcall_info->actions_len,
 					  user_skb);
+		/* The dumped actions can be longer than acts_origlen.  Leave
+		 * them out if they take the room of the remaining attributes.
+		 */
+		if (!err && skb_tailroom(user_skb) < tail_size)
+			err = -EMSGSIZE;
 		if (!err)
 			nla_nest_end(user_skb, nla);
 		else

---
base-commit: 38541e1876059ae879107224d2e9e86d11bb7504
change-id: 20261227-ovs-upcall-room-b1f6ac712ef4

Best regards,
--  
SefFox <seffox@proton.me>

