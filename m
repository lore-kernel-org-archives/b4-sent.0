From: Shahak Morag <smorag@akamai.com>
Date: Wed, 30 Dec 2026 16:44:58 +0200
Subject: [PATCH net v2] ppp: check privileges for PPPIOCBRIDGECHAN across
 network namespaces
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-p-22-v2-1-176339ba109c@akamai.com>
X-B4-Tracking: v=1; b=H4sIAOkYNWsC/y2NQQ6CMBBFr0JmbQ0dUMCV9zAspnWQ0VBIi0RDu
 LsFXL6fl/dnCOyFA1ySGTxPEqR3EfCQgG3JPVjJPTJgimeNWKpBISrm0jQmqzLSBqI6eG7ks2V
 u4HiEeh/D2zzZjmtg1VoJY++/29mkN/nfrfbupJVWRUFkT3lW5Jhe6UUdydH2HdTLsvwArqc0u
 bAAAAA=
X-Change-ID: 20261228-p-22-ee8bfb393a1b
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Tom Parkin <tparkin@katalix.com>, Willem de Bruijn <willemb@google.com>
Cc: linux-ppp@vger.kernel.org, netdev@vger.kernel.org, 
 Arad Cohen <arcohen@akamai.com>, Simon Horman <horms@kernel.org>, 
 Jonathan Corbet <corbet@lwn.net>, Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, linux-doc@vger.kernel.org, 
 stable@vger.kernel.org, Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798641898; l=4670;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=7RPKApC/nIr+4XF8AbenX8VS2B+IxnIJuUKCmYBBDmY=;
 b=P/RRoUIh/BozQSA4Oqns3OwqmznWAU3Do68wDdTgCFcpNfLUoktJEz9ljAd6Uf3PJue2EwEtD
 z6W7Q5WBF2lCQutw/qtWSanm1htZmG/5eILkzQ5Gf+cqjQLm3wC1a+k
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PPPIOCBRIDGECHAN is issued on a /dev/ppp file that is already attached
to a channel, so it never reaches the CAP_NET_ADMIN check that
ppp_unattached_ioctl() does for the target namespace. It still looks
up the target channel in current->nsproxy->net_ns.

A user with no privileges in the initial namespaces, but with access to
/dev/ppp (only root has it by default), can attach a channel in its own
user and network namespace, pass the file to a process in the initial
namespace and bridge it to a host PPP channel that is not yet
connected. It can then read and inject traffic on that session, and the
owner can no longer connect the channel.

Require CAP_NET_ADMIN in the namespace of the target channel if it is
not the namespace of the channel the file is attached to. Bridging
between two namespaces stays possible for a privileged caller, and
nothing changes for bridging inside one namespace.

Found with an AI-assisted code review and reproduced on an unmodified
kernel, without error injection, with PPPoE over veth and /dev/ppp made
accessible to uid 1000: the user read and injected frames on a host
session, and PPPIOCCONNECT on the host channel failed with -EINVAL.
With this patch the same reproducer gets -EPERM and the host session is
not affected. The ppp selftests were not run; none of them uses
PPPIOCBRIDGECHAN.

The fix and this message were written with AI assistance.

Fixes: 4cf476ced45d ("ppp: add PPPIOCBRIDGECHAN and PPPIOCUNBRIDGECHAN ioctls")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Tested on net at commit a522a9955927 (x86_64, KASAN, lockdep, QEMU/KVM).
Bridging still works for root between two namespaces and inside one, and
for an unprivileged user inside its own namespace. Not tested with pppd
or L2TP daemons.
A reproducer is available to the maintainers on request.

Changes in v2:
- keep bridging between namespaces working for privileged callers: v1
  changed the lookup and broke it, v2 checks CAP_NET_ADMIN instead
- document the new error
- say who can reach this and how it was reproduced and tested
- new subject and description
- Link to v1: https://patch.msgid.link/20261229-p-22-v1-1-77aac5437420@akamai.com
---
 Documentation/networking/ppp_generic.rst |  4 +++-
 drivers/net/ppp/ppp_generic.c            | 12 +++++++++++-
 2 files changed, 14 insertions(+), 2 deletions(-)

diff --git a/Documentation/networking/ppp_generic.rst b/Documentation/networking/ppp_generic.rst
index 66a235f7d448..8257ee9e5433 100644
--- a/Documentation/networking/ppp_generic.rst
+++ b/Documentation/networking/ppp_generic.rst
@@ -323,7 +323,9 @@ channel are:
   not be part of a bridge at the same time as being part of a unit.
   This ioctl will return an EALREADY error if the channel is already
   part of a bridge or unit, or ENXIO if the requested channel does not
-  exist.
+  exist.  It will return an EPERM error if the file belongs to a channel
+  in another network namespace and the caller does not have CAP_NET_ADMIN
+  in its own network namespace.
 
 * PPPIOCUNBRIDGECHAN performs the inverse of PPPIOCBRIDGECHAN, unbridging
   a channel pair.  This ioctl will return an EINVAL error if the channel
diff --git a/drivers/net/ppp/ppp_generic.c b/drivers/net/ppp/ppp_generic.c
index 040f7f216037..2ece7c613320 100644
--- a/drivers/net/ppp/ppp_generic.c
+++ b/drivers/net/ppp/ppp_generic.c
@@ -747,6 +747,7 @@ static long ppp_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
 		struct channel *pch, *pchb;
 		struct ppp_channel *chan;
 		struct ppp_net *pn;
+		struct net *net;
 
 		pch = PF_TO_CHANNEL(pf);
 
@@ -764,8 +765,17 @@ static long ppp_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
 		case PPPIOCBRIDGECHAN:
 			if (get_user(unit, p))
 				break;
+			net = current->nsproxy->net_ns;
+			/* The file can come from another network namespace.
+			 * Reaching a channel of the caller's namespace with
+			 * it takes privileges in that namespace.
+			 */
+			err = -EPERM;
+			if (!net_eq(net, pch->chan_net) &&
+			    !ns_capable(net->user_ns, CAP_NET_ADMIN))
+				break;
 			err = -ENXIO;
-			pn = ppp_pernet(current->nsproxy->net_ns);
+			pn = ppp_pernet(net);
 			spin_lock_bh(&pn->all_channels_lock);
 			pchb = ppp_find_channel(pn, unit);
 			/* Hold a reference to prevent pchb being freed while

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-22-ee8bfb393a1b

Best regards,
--  
Shahak Morag <smorag@akamai.com>

