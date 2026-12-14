From: Petr Hodina <petr.hodina@protonmail.com>
Date: Tue, 15 Dec 2026 00:31:45 +0100
Subject: [PATCH v2 1/2] dfu: expand ${...} env references in dfu_alt_info
 before parsing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-b4-dfu-alt-info-env-expand-v2-1-c3dd6447f5cd@protonmail.com>
References: <20261215-b4-dfu-alt-info-env-expand-v2-0-c3dd6447f5cd@protonmail.com>
In-Reply-To: <20261215-b4-dfu-alt-info-env-expand-v2-0-c3dd6447f5cd@protonmail.com>
To: u-boot@lists.u-boot-project.org, Sumit Garg <sumit.garg@kernel.org>, 
 u-boot-qcom@groups.io
Cc: Mattijs Korpershoek <mkorpershoek@kernel.org>, 
 Tom Rini <trini@konsulko.com>, Sean Anderson <sean.anderson@linux.dev>, 
 Casey Connolly <casey.connolly@linaro.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Antony Kurniawan Soemardi <linux@smankusors.com>, 
 Petr Pavlata <petr@acrux.cz>, David Heidelberg <david@ixit.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>, 
 Lukasz Majewski <lukma@nabladev.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Balaji Selvanathan <balaji.selvanathan@oss.qualcomm.com>, 
 Michael Srba <Michael.Srba@seznam.cz>, Lukasz Majewski <lukma@nabladev.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797291126; l=1726;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=AaeD0RclJtZe2xskvX+vRk2bpEMrkRvjwiUWR94nLZU=;
 b=hEDQNm+P3CRCxNhDjFFzFNrhvM1NUzdqtMuY7uswAUiHpyMywUSAMFEoUUARxU1z0DiTHtEnp
 NrMmv6DiiQ9DOMLJGkDuAfX+y7cyRxAmaCxi58A+xcapKZGj1FmTloi
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

As dfu_alt_info is read via env_get() it needs to expand the ${var}
references using cli_simple_process_macros.

Pick the buffer size of DFU_ALT_BUF_LEN (1K) or the length of the string if
that is longer. Fail with -ENOSPC rather than parse a truncated string.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
 drivers/dfu/dfu.c | 17 ++++++++++++++++-
 1 file changed, 16 insertions(+), 1 deletion(-)

diff --git a/drivers/dfu/dfu.c b/drivers/dfu/dfu.c
index 90d8b45ce8a..233e7a14844 100644
--- a/drivers/dfu/dfu.c
+++ b/drivers/dfu/dfu.c
@@ -6,6 +6,7 @@
  * author: Lukasz Majewski <l.majewski@samsung.com>
  */
 
+#include <cli.h>
 #include <env.h>
 #include <errno.h>
 #include <log.h>
@@ -15,9 +16,12 @@
 #include <dfu.h>
 #include <hash.h>
 #include <linux/list.h>
+#include <linux/sizes.h>
 #include <linux/compiler.h>
 #include <linux/printk.h>
 
+#define DFU_ALT_BUF_LEN		SZ_1K
+
 LIST_HEAD(dfu_list);
 static int dfu_alt_num;
 static int alt_num_cnt;
@@ -164,6 +168,7 @@ int dfu_init_env_entities(char *interface, char *devstr)
 {
 	const char *str_env;
 	char *env_bkp;
+	size_t size;
 	int ret = 0;
 
 	dfu_reinit_needed = false;
@@ -178,7 +183,17 @@ int dfu_init_env_entities(char *interface, char *devstr)
 		return -EINVAL;
 	}
 
-	env_bkp = strdup(str_env);
+	size = max((size_t)DFU_ALT_BUF_LEN, strlen(str_env) + 1);
+	env_bkp = malloc(size);
+	if (!env_bkp)
+		return -ENOMEM;
+
+	if (cli_simple_process_macros(str_env, env_bkp, size)) {
+		pr_err("\"dfu_alt_info\" is too long after expansion\n");
+		free(env_bkp);
+		return -ENOSPC;
+	}
+
 	if (!interface && !devstr)
 		ret = dfu_config_interfaces(env_bkp);
 	else

-- 
2.56.1

