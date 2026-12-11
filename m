From: Nicholas Velten <nicholasfvelten@gmail.com>
Date: Fri, 11 Dec 2026 14:09:10 -0300
Subject: [PATCH v2] usb: gadget: u_ether: refuse to re-register a failed
 net_device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-fix-gadget-netdev-reregister-v2-1-b409c8d162be@gmail.com>
X-B4-Tracking: v=1; b=H4sIADUuHGsC/42NQQ6CMBBFr0Jm7ZiWIKauvIdhUdppqREw09poC
 He34AVcvuT99xeIxIEiXKoFmHKIYZ4K1IcKzKAnTxhsYahF3UohG3ThjV5bTwknSpYyMjH5EBM
 xnk/GNUIJ7aiHkngyFX/P37ofx1d/J5O25mYMZTjzZ//PcvP+vMoSJQrXK6mUslq0Vz/q8Diae
 YRuXdcvB7tmetoAAAA=
X-Change-ID: 20261014-fix-gadget-netdev-reregister-75cf4090afeb
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-usb@vger.kernel.org, linux-kernel@vger.kernel.org, 
 syzbot+85ede281798faf736677@syzkaller.appspotmail.com, 
 Nicholas Velten <nicholasfvelten@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797008959; l=4493;
 i=nicholasfvelten@gmail.com; s=20261014; h=from:subject:message-id;
 bh=eQmp/nqaUIQDgNXDXUfVuBoC1ns2uVYDnkOT3/3raKM=;
 b=6TIEYV47NWv883+1bT/Thn5KzMmM3ad5u0H7tUC4Bo3DbANhiO/1Ce71rvC3vb3qUJrEfRLlN
 XB7Cs8jQCaVCcFJnnMq1m1+rjSSAjy43pTx3pG0aXmJEGaeaRDTTA6Q
X-Developer-Key: i=nicholasfvelten@gmail.com; a=ed25519;
 pk=WVTZgm6yXQ+XrhULAObg4lwcHPhhxAXrAY+YY6svXzg=
X-Endpoint-Received: by B4 Relay for nicholasfvelten@gmail.com/20261014 with auth_id=1173
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When register_netdevice() fails in or after netdev_register_kobject(),
it returns an error but leaves the net_device in NETREG_UNREGISTERED.
Such a device can never be registered again; the only valid thing to do
with it is free_netdev().

The configfs Ethernet functions (ECM, EEM, NCM, RNDIS and subset)
allocate their net_device once per function instance and register it
from the bind callback, retrying on every bind for as long as the device
is not registered (formerly tracked by a "bound" flag, now by
device_is_registered()). After a failed registration the next bind
therefore calls register_netdev() on an NETREG_UNREGISTERED device and
hits the BUG_ON() at the top of register_netdevice():

  kernel BUG at net/core/dev.c:11440!
  Oops: invalid opcode: 0000 [#1] SMP KASAN NOPTI
  RIP: 0010:register_netdevice+0xc21/0x1d00
  Call Trace:
   register_netdev
   gether_register_netdev
   ncm_bind
   usb_add_function
   configfs_composite_bind
   gadget_bind_driver
   ...
   gadget_dev_desc_UDC_store

syzbot hits this by binding a gadget from a memory cgroup with a tiny
limit, which makes the memcg-accounted allocations in
netdev_register_kobject() fail. That is why its bisection lands on
commit 425b9c7f51c9 ("memcg: accounting for objects allocated for new
netdevice"): that commit made the failure reachable that way, while the
retry itself is much older.

Refuse to register a net_device that is not NETREG_UNINITIALIZED in
gether_register_netdev(), which all of these functions use, so that the
bind fails with -EINVAL instead of crashing. The function instance has
to be recreated to get a usable net_device again.

Reproduced with fail-nth fault injection on the allocations of the
write() to the gadget's UDC attribute, binding again without injection
after each failed bind, using a fresh function instance per iteration:
without this change NCM, ECM and RNDIS hit the BUG_ON() at the 16th
injected allocation; with it, 400 iterations for NCM and 300 each for
ECM, EEM, RNDIS and subset complete with no BUG or KASAN report.

Fixes: 40d133d7f542 ("usb: gadget: f_ncm: convert to new function interface with backward compatibility")
Reported-by: syzbot+85ede281798faf736677@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=85ede281798faf736677
Signed-off-by: Nicholas Velten <nicholasfvelten@gmail.com>
---
The syzbot C reproducer did not reach the gadget bind in my virtme-ng
guest (its sandbox setup appears to fail there), so I reproduced with a
small fail-nth program instead. I can post it if useful.

Not tested: architectures other than x86_64, and the legacy (non-configfs)
gadgets that also call gether_register_netdev() (g_ether, g_multi,
g_ffs); they register once from their bind path and should be unaffected.

The f_phonet counterpart, where the failed device is freed instead and
the retry becomes a use-after-free, is posted separately:
https://lore.kernel.org/all/20261014-fix-phonet-free-on-failure-v1-1-3c93c48e7527@gmail.com/

Also touching gether_register_netdev(), without conflict:
"usb: gadget: u_ether: Fix NULL pointer deref in debug logging".

I used an AI assistant (Claude, claude-opus-5-5) to help analyze the
syzbot report, write the fail-nth reproducer and draft the patch and
changelog. I reviewed and tested the result myself. v1 disclosed this
with a trailer that has since been removed from the process docs, so
it is disclosed here instead.
---
Changes in v2:
- Drop the comment above the reg_state check (Greg)
- Drop the Assisted-by: trailer; AI use is disclosed above instead
- Link to v1: https://patch.msgid.link/20261014-fix-gadget-netdev-reregister-v1-1-0fb91999da06@gmail.com
---
 drivers/usb/gadget/function/u_ether.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/usb/gadget/function/u_ether.c b/drivers/usb/gadget/function/u_ether.c
index 59d85d6a84a8..c8270b1baec3 100644
--- a/drivers/usb/gadget/function/u_ether.c
+++ b/drivers/usb/gadget/function/u_ether.c
@@ -865,6 +865,10 @@ int gether_register_netdev(struct net_device *net)
 
 	if (!net->dev.parent)
 		return -EINVAL;
+
+	if (net->reg_state != NETREG_UNINITIALIZED)
+		return -EINVAL;
+
 	dev = netdev_priv(net);
 	g = dev->gadget;
 

---
base-commit: a90ee4305c4a5df72c11b31dacfdc76e00fcf78a
change-id: 20261014-fix-gadget-netdev-reregister-75cf4090afeb

Best regards,
--  
Nicholas Velten <nicholasfvelten@gmail.com>

