From: Shahak Morag <smorag@akamai.com>
Date: Tue, 29 Dec 2026 14:47:18 +0200
Subject: [PATCH net] ppp: look up PPPIOCBRIDGECHAN target in the channel's
 netns
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-p-22-v1-1-77aac5437420@akamai.com>
X-B4-Tracking: v=1; b=H4sIANWrM2sC/yWMQQqDMBQFryJvbaD5gaJeRVwYfba/iyiJiiDe3
 bRdzjDMicSoTGiKE5G7Jp1DBlsWGN59eNHomBnykKcVqcxiRAxZ+cm72vXWI6dL5KTHb9MicEX
 3l2nzHw7rd4DrugEW8EuEbQAAAA==
X-Change-ID: 20261228-p-22-ee8bfb393a1b
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Tom Parkin <tparkin@katalix.com>
Cc: linux-ppp@vger.kernel.org, netdev@vger.kernel.org, 
 Arad Cohen <arcohen@akamai.com>, stable@vger.kernel.org, 
 Shahak Morag <smorag@akamai.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798548437; l=2310;
 i=smorag@akamai.com; s=20261228; h=from:subject:message-id;
 bh=rKyz9MwWW4Z+1lXWIFNlbh5v6+46NjH71R18CWKVMnA=;
 b=Le8Zr/8ZRZcfYVKM+IDXwW1t7DqEGkyPHXr6gp0JmATx4nrePQehtGgd+iGTQaLTeaDJbxNqe
 IRAOB722gASCmfHmNqKJDaAJFRcq1hnqg54HBKa6Syfxh7YRkZLekhv
X-Developer-Key: i=smorag@akamai.com; a=ed25519;
 pk=q1prGq9QL1BKPmff6tqQEAiGPqJMbq6axbIXMryVotQ=
X-Endpoint-Received: by B4 Relay for smorag@akamai.com/20261228 with auth_id=2027
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

PPPIOCBRIDGECHAN is issued on a /dev/ppp file that is already attached
to a channel, so it never reaches the CAP_NET_ADMIN check that
ppp_unattached_ioctl() does for the target namespace. It still looks
up the target channel in current->nsproxy->net_ns.

A user with no privileges in the initial namespaces can attach a
channel in its own user and network namespace, pass the file to a
process in the initial namespace and bridge it to a host PPP channel
that is not yet connected. It can then read and inject traffic on that
session, and the owner can no longer connect the channel.

Look up the target in the channel's own namespace, as
ppp_connect_channel() does for PPPIOCCONNECT.

Found with an AI-assisted code review.

Fixes: 4cf476ced45d ("ppp: add PPPIOCBRIDGECHAN and PPPIOCUNBRIDGECHAN ioctls")
Cc: stable@vger.kernel.org
Co-developed-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Arad Cohen <arcohen@akamai.com>
Signed-off-by: Shahak Morag <smorag@akamai.com>
---
Retested on linux-next 20261221 (x86_64, KASAN, QEMU/KVM): the bug
reproduces without this patch and does not with it.
A reproducer is available to the maintainers on request.
Tested in QEMU with the reproducer (PPPoE over veth, unprivileged user
namespace); not tested with pppd or L2TP daemons.
---
 drivers/net/ppp/ppp_generic.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ppp/ppp_generic.c b/drivers/net/ppp/ppp_generic.c
index 040f7f216037..430f82780ec3 100644
--- a/drivers/net/ppp/ppp_generic.c
+++ b/drivers/net/ppp/ppp_generic.c
@@ -765,7 +765,11 @@ static long ppp_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
 			if (get_user(unit, p))
 				break;
 			err = -ENXIO;
-			pn = ppp_pernet(current->nsproxy->net_ns);
+			/* Only bridge to channels of the network namespace
+			 * this channel belongs to (and was authorised in),
+			 * not of the caller's current namespace.
+			 */
+			pn = ppp_pernet(pch->chan_net);
 			spin_lock_bh(&pn->all_channels_lock);
 			pchb = ppp_find_channel(pn, unit);
 			/* Hold a reference to prevent pchb being freed while

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261228-p-22-ee8bfb393a1b

Best regards,
--  
Shahak Morag <smorag@akamai.com>

