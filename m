From: Joel Granados <joel.granados@kernel.org>
Date: Wed, 02 Dec 2026 13:39:44 +0100
Subject: [PATCH] net: Const qualify {ucma,iwcm}_ctl_table
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261202-master-v1-1-2b721acc04fc@kernel.org>
X-B4-Tracking: v=1; b=H4sIAI8REGsC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIKGbm1hcklqka5KWmmJhaZxobGmaqARUXFCUmpZZATYoOra2FgCnKG4
 GWAAAAA==
X-Change-ID: 20261202-master-4fed893a395a
To: Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: linux-rdma@vger.kernel.org, Joel Granados <joel.granados@kernel.org>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1938;
 i=joel.granados@kernel.org; h=from:subject:message-id;
 bh=yw4Z3SAuUCNDYUZo/5B1GLFOLNQpTCiZSn2Nwj+tNCU=;
 b=owJ4nAHtARL+kA0DAAoBupfNUreWQU8ByyZiAGsQEZD4VpvMbyOGNtsa2nZFCscLfArDfpCgk
 QoohY9dvpBjMYkBswQAAQoAHRYhBK5HCVcl5jElzssnkLqXzVK3lkFPBQJrEBGQAAoJELqXzVK3
 lkFP4VEL/3l4zT4P+tuLyd5rqpPDuH+ElNYGNiJ3CMaR8nyXp3rAI1TP756ScAy52vReguLPQb2
 MLy1RWaYtP15hzQDyFOyPOtebkfZz+BQfeC72xo6H7rInFwCkGVadwmzQOio2uNLAiWXIDpCSa5
 48BaMfsIYfsxj5p/QUBHXrxo/k0nl04cPMEE6T/bJVQK+q7Tb4Fihtt66xMUCb/98DDjgoEdKfQ
 pauZdEJPrLf5b9CTLlByR8gyfh3ApIj1MLHMq+hzPidI44fafX5+PVPPXw65KKEDse3W8vhGzaV
 vrjhjv0EJSoEFvNK7i1DK8AdDPTlimSko7DgRIiTMhdYVLqc5+qJvvKo+s0MH+rb823OnmQWCqn
 DYeP17zB+8JVj8bqir0AcFfBlzkfXPZ1SCbDd5L3ev6k8lFTPbHYk06K3pXnRuVLojOw/KHkNYn
 Vkvji+KTv2rcNZ4OltldsyWFBvc19+JrjZlIu5TnMNHmM686LcYT4VVFrpz+fc/STIalEtpEeD8
 3Y=
X-Developer-Key: i=joel.granados@kernel.org; a=openpgp;
 fpr=F1F8E46D30F0F6C4A45FF4465895FAAC338C6E77
X-Endpoint-Received: by B4 Relay for joel.granados@kernel.org/default with auth_id=239
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Const qualify {ucma,iwcm}_ctl_table arrays. Commit ef6cb145e216 ("net:
enforce net sysctl registration") allows the ctl_table array to be
const. This is part of the bigger effort to const qualify the ctl_table
arrays that started with commit 1751f872cc97f ("treewide: const qualify
ctl_tables where applicable").

Const qualifying {ucma,iwcm}_ctl_tables avoids unwanted modification
of ctl_table entries as everything resides in .rodata.

Signed-off-by: Joel Granados <joel.granados@kernel.org>
---
 drivers/infiniband/core/iwcm.c | 2 +-
 drivers/infiniband/core/ucma.c | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/infiniband/core/iwcm.c b/drivers/infiniband/core/iwcm.c
index 4b05867dad895afcd70fcd7a63fe678c738906e8..6eaa84bd6c44247c37ee25c3cced67487cd6088c 100644
--- a/drivers/infiniband/core/iwcm.c
+++ b/drivers/infiniband/core/iwcm.c
@@ -102,7 +102,7 @@ struct iwcm_work {
 static unsigned int default_backlog = 256;
 
 static struct ctl_table_header *iwcm_ctl_table_hdr;
-static struct ctl_table iwcm_ctl_table[] = {
+static const struct ctl_table iwcm_ctl_table[] = {
 	{
 		.procname	= "default_backlog",
 		.data		= &default_backlog,
diff --git a/drivers/infiniband/core/ucma.c b/drivers/infiniband/core/ucma.c
index a15182f7a7c5baec5e0738a229b1665c20433980..7dbee95f3bc201a64d29809e63e92de132a7db0f 100644
--- a/drivers/infiniband/core/ucma.c
+++ b/drivers/infiniband/core/ucma.c
@@ -63,7 +63,7 @@ MODULE_LICENSE("Dual BSD/GPL");
 static unsigned int max_backlog = 1024;
 
 static struct ctl_table_header *ucma_ctl_table_hdr;
-static struct ctl_table ucma_ctl_table[] = {
+static const struct ctl_table ucma_ctl_table[] = {
 	{
 		.procname	= "max_backlog",
 		.data		= &max_backlog,

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261202-master-4fed893a395a

Best regards,
-- 
Joel Granados <joel.granados@kernel.org>

