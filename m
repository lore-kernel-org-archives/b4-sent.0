From: Igor Velkov <iav@iav.lv>
Date: Fri, 11 Dec 2026 02:14:14 +0000
Subject: [PATCH 1/6] net: lwip: wget: keep the download size in 64 bits
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-wget-unpack-v1-1-f1224fdfb171@iav.lv>
References: <20261211-b4-wget-unpack-v1-0-f1224fdfb171@iav.lv>
In-Reply-To: <20261211-b4-wget-unpack-v1-0-f1224fdfb171@iav.lv>
To: Jerome Forissier <jerome.forissier@arm.com>, 
 Tom Rini <trini@konsulko.com>
Cc: Simon Glass <sjg@chromium.org>, 
 Heinrich Schuchardt <xypron.glpk@gmx.de>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Adriano Cordova <adrianox@gmail.com>, 
 James Hilliard <james.hilliard1@gmail.com>, u-boot@lists.u-boot-project.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1369; i=iav@iav.lv;
 h=from:subject:message-id; bh=l4UITliyS1ICcHwQyqyuegUZYmzbC+eIDf3ak9OSjcs=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNnSMeXv2Ds/r2svXb1M68b/OUJf331bt0hJTLg7rW7mn
 x+tdolLOkpZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBEFixi+Geos/nwe4HArvvG
 TbE+RprsUonGL1cc1Zqdd7LRSeJ5qj8jw9uvDvuTH54/+9HwpOa8bSHeL6U1yiODs49FibZt3r7
 ckxUA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wget counts the download in 64 bits, and a download through a sink can
pass 4 GiB also on a 32-bit board, but file_size, which the struct
documents as the download size, is a ulong. Make it u64 like the
counter. No caller reads it after a sink download yet; the callers that
read it after a download into memory are not affected, since such a
download fits in a ulong.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 include/net-common.h | 2 +-
 net/lwip/wget.c      | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/include/net-common.h b/include/net-common.h
index d77a0b13b54..684c1c01ddc 100644
--- a/include/net-common.h
+++ b/include/net-common.h
@@ -672,7 +672,7 @@ enum wget_http_method {
 struct wget_http_info {
 	enum wget_http_method method;
 	u32 status_code;
-	ulong file_size;
+	u64 file_size;
 	u64 buffer_size;
 	bool set_bootdev;
 	bool check_buffer_size;
diff --git a/net/lwip/wget.c b/net/lwip/wget.c
index e6c2707c4c1..508ebeb1465 100644
--- a/net/lwip/wget.c
+++ b/net/lwip/wget.c
@@ -75,7 +75,7 @@ static void wget_lwip_fill_info(struct pbuf *hdr, u16_t hdr_len, u64_t hdr_cont_
 
 static void wget_lwip_set_file_size(u64_t rx_content_len)
 {
-	wget_info->file_size = (ulong)rx_content_len;
+	wget_info->file_size = rx_content_len;
 }
 
 bool wget_validate_uri(char *uri);

-- 
2.43.0

