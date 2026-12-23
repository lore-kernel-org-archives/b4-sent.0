From: Igor Velkov <iav@iav.lv>
Date: Wed, 23 Dec 2026 23:48:11 +0000
Subject: [PATCH 7/8] scsi: sandbox: support writes and 16-byte commands
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-scsi-above-2tib-v1-7-9d4eb81deb03@iav.lv>
References: <20261223-scsi-above-2tib-v1-0-9d4eb81deb03@iav.lv>
In-Reply-To: <20261223-scsi-above-2tib-v1-0-9d4eb81deb03@iav.lv>
To: Tom Rini <trini@konsulko.com>, 
 Mark Langsdorf <mark.langsdorf@gmail.com>, Andre Przywara <osp@andrep.de>, 
 u-boot@lists.u-boot-project.org, Gabe Black <gabeblack@chromium.org>, 
 Hung-Te Lin <hungte@chromium.org>, 
 Varadarajan Narayanan <quic_varada@quicinc.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Piotr Wilczek <p.wilczek@samsung.com>
Cc: Aswin Murugan <aswin.murugan@oss.qualcomm.com>, 
 Aristo Chen <aristo.chen@canonical.com>, 
 Jorge Ramirez-Ortiz <jorge.ramirez@oss.qualcomm.com>, 
 Alexey Charkov <alchark@flipper.net>, 
 =?utf-8?q?=C5=81ukasz_Majewski?= <l.majewski@samsung.com>, 
 Peng Fan <peng.fan@nxp.com>, Casey Connolly <casey.connolly@linaro.org>, 
 Denis Mukhin <dmukhin@ford.com>, Neil Armstrong <neil.armstrong@linaro.org>, 
 Ricardo Pardini <ricardo@pardini.net>, Shi Liang <dolphine1209@gmail.com>, 
 Urvashi Sharma <urvashi.sharma@oss.qualcomm.com>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=5125; i=iav@iav.lv;
 h=from:subject:message-id; bh=QKIEVK5rDrCN3ObUqbVPuSzb9PQOuJ5v9EuOB2rTzAY=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNk6sQeXf24yXXyaZyvT1os+vKcVuAwPaM3S9r32fJL2A
 5YpdnvmdpSyMIhxMciKKbJMOKRxK2PJ1b/+HuYPYOawMoEMYeDiFICJ3GJl+Gdp//uKxKnOQJFj
 m666fPKWjt+83LHzlqXUJC/bV09P7r3G8E/dzJH1/gV7PvWIBxmrHt59vF13s+ZB8+vBHS7/3D9
 8W8QIAA==
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The sandbox SCSI driver returns an error for a write, although the emulator
already decodes WRITE(10). Write the data to the backing file, and close
the file when the device is removed.

Add READ(16), WRITE(16) and READ CAPACITY(16) to the emulator, so that a
disk with more than 2^32 blocks can be tested.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 drivers/scsi/sandbox_scsi.c | 18 ++++++++++++++++--
 drivers/scsi/scsi_emul.c    | 35 ++++++++++++++++++++++++++++++-----
 include/scsi_emul.h         |  2 +-
 3 files changed, 47 insertions(+), 8 deletions(-)

diff --git a/drivers/scsi/sandbox_scsi.c b/drivers/scsi/sandbox_scsi.c
index 5f0b01d86d5..b48de0a1531 100644
--- a/drivers/scsi/sandbox_scsi.c
+++ b/drivers/scsi/sandbox_scsi.c
@@ -49,7 +49,7 @@ static int sandbox_scsi_exec(struct udevice *dev, struct scsi_cmd *req)
 	} else if (ret == SCSI_EMUL_DO_READ && priv->fd != -1) {
 		long bytes_read;
 
-		log_debug("read %x %x\n", info->seek_block, info->read_len);
+		log_debug("read %llx %x\n", info->seek_block, info->read_len);
 		os_lseek(priv->fd, info->seek_block * info->block_size,
 			 OS_SEEK_SET);
 		bytes_read = os_read(priv->fd, req->pdata, info->buff_used);
@@ -57,6 +57,16 @@ static int sandbox_scsi_exec(struct udevice *dev, struct scsi_cmd *req)
 			return bytes_read;
 		if (bytes_read != info->buff_used)
 			return -EIO;
+	} else if (ret == SCSI_EMUL_DO_WRITE && priv->fd != -1) {
+		long bytes_written;
+
+		log_debug("write %llx %x\n", info->seek_block, info->write_len);
+		if (os_lseek(priv->fd, info->seek_block * info->block_size,
+			     OS_SEEK_SET) < 0)
+			return -EIO;
+		bytes_written = os_write(priv->fd, req->pdata, info->buff_used);
+		if (bytes_written != info->buff_used)
+			return -EIO;
 	} else if (!ret) {
 		req->pdata = info->buff;
 		info->phase = SCSIPH_STATUS;
@@ -104,7 +114,9 @@ static int sandbox_scsi_probe(struct udevice *dev)
 	info->block_size = SANDBOX_SCSI_BLOCK_LEN;
 
 	if (priv->pathname) {
-		priv->fd = os_open(priv->pathname, OS_O_RDONLY);
+		priv->fd = os_open(priv->pathname, OS_O_RDWR);
+		if (priv->fd == -1)
+			priv->fd = os_open(priv->pathname, OS_O_RDONLY);
 		if (priv->fd != -1) {
 			ret = os_get_filesize(priv->pathname, &info->file_size);
 			if (ret)
@@ -123,6 +135,8 @@ static int sandbox_scsi_remove(struct udevice *dev)
 	struct sandbox_scsi_priv *priv = dev_get_priv(dev);
 	struct scsi_emul_info *info = &priv->eminfo;
 
+	if (priv->fd != -1)
+		os_close(priv->fd);
 	free(info->buff);
 
 	return 0;
diff --git a/drivers/scsi/scsi_emul.c b/drivers/scsi/scsi_emul.c
index d1bb926b713..17c48095208 100644
--- a/drivers/scsi/scsi_emul.c
+++ b/drivers/scsi/scsi_emul.c
@@ -15,6 +15,7 @@
 #include <log.h>
 #include <scsi.h>
 #include <scsi_emul.h>
+#include <asm/unaligned.h>
 
 int sb_scsi_emul_command(struct scsi_emul_info *info,
 			 const struct scsi_cmd *req, int len)
@@ -41,17 +42,29 @@ int sb_scsi_emul_command(struct scsi_emul_info *info,
 		break;
 	case SCSI_RD_CAPAC: {
 		struct scsi_read_capacity_resp *resp = (void *)info->buff;
-		uint blocks;
+		u64 last = 0;
 
 		if (info->file_size)
-			blocks = info->file_size / info->block_size - 1;
-		else
-			blocks = 0;
-		resp->last_block_addr = cpu_to_be32(blocks);
+			last = info->file_size / info->block_size - 1;
+		resp->last_block_addr = cpu_to_be32(min_t(u64, last, U32_MAX));
 		resp->block_len = cpu_to_be32(info->block_size);
 		info->buff_used = sizeof(*resp);
 		break;
 	}
+	case SCSI_RD_CAPAC16: {
+		u8 resp[16] = {};
+
+		if (info->file_size)
+			put_unaligned_be64(info->file_size / info->block_size - 1,
+					   resp);
+		put_unaligned_be32(info->block_size, &resp[8]);
+
+		info->alloc_len = get_unaligned_be32(&req->cmd[10]);
+		info->buff_used = min_t(uint, info->alloc_len, sizeof(resp));
+		memset(info->buff, '\0', sizeof(resp));
+		memcpy(info->buff, resp, info->buff_used);
+		break;
+	}
 	case SCSI_READ10: {
 		const struct scsi_read10_req *read_req = (void *)req;
 
@@ -70,6 +83,18 @@ int sb_scsi_emul_command(struct scsi_emul_info *info,
 		ret = SCSI_EMUL_DO_WRITE;
 		break;
 	}
+	case SCSI_READ16:
+		info->seek_block = get_unaligned_be64(&req->cmd[2]);
+		info->read_len = get_unaligned_be32(&req->cmd[10]);
+		info->buff_used = info->read_len * info->block_size;
+		ret = SCSI_EMUL_DO_READ;
+		break;
+	case SCSI_WRITE16:
+		info->seek_block = get_unaligned_be64(&req->cmd[2]);
+		info->write_len = get_unaligned_be32(&req->cmd[10]);
+		info->buff_used = info->write_len * info->block_size;
+		ret = SCSI_EMUL_DO_WRITE;
+		break;
 	default:
 		debug("Command not supported: %x\n", req->cmd[0]);
 		ret = -EPROTONOSUPPORT;
diff --git a/include/scsi_emul.h b/include/scsi_emul.h
index d439f7c00c2..f48c39a10d6 100644
--- a/include/scsi_emul.h
+++ b/include/scsi_emul.h
@@ -35,7 +35,7 @@ struct scsi_emul_info {
 	const char *product;
 	int block_size;
 	loff_t file_size;
-	int seek_block;
+	u64 seek_block;
 
 	/* state maintained by the emulator: */
 	enum scsi_cmd_phase phase;

-- 
2.53.0

