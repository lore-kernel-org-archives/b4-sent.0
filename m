From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 00:07:04 +0800
Subject: [PATCH v3 2/2] HID: intel-ish-hid: Allocate hid_devices for
 MAX_HID_DEVICES entries
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-ishtp-hid-buffers-v3-2-1dff00637cb7@gmail.com>
References: <20261206-ishtp-hid-buffers-v3-0-1dff00637cb7@gmail.com>
In-Reply-To: <20261206-ishtp-hid-buffers-v3-0-1dff00637cb7@gmail.com>
To: Jiri Kosina <jikos@kernel.org>, 
 Srinivas Pandruvada <srinivas.pandruvada@linux.intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-input@vger.kernel.org, 
 Benjamin Tissoires <bentiss@kernel.org>, Zhang Lixu <lixu.zhang@intel.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796486823; l=1839;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=zn0FygrTUlrdwPJ+bu6QujesnB82NbjsrpJLJdKQdq4=;
 b=eqReB2NQiyNdNzmon1GMz0q+Nklh4cmkK2wPP8z4gZazxDPzcrqpKttiuTka7DJkXn8d0BKe2
 0+lYwduu4yaBIuO7dyHArQH8o9Ymf69IWpPTMf47pfI3Lp0BUWSlOr7
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

process_recv() allocates hid_devices only when it is NULL, with the
count of the first ENUM_DEVICES response. It then copies as many
entries as each response announces. A later response with a larger
count, for example after an ISH reset, can write past the array.

Allocate the array once for MAX_HID_DEVICES entries, the size of the
other per-device arrays. The array is never reallocated, because
hid_ishtp_cl_init() and the request paths read it without a lock.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware.

Fixes: 0b28cb4bcb17 ("HID: intel-ish-hid: ISH HID client driver")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
v3:
- Allocate MAX_HID_DEVICES entries instead of U8_MAX, as Zhang Lixu
  suggested.
- Rebase on hid.git for-next.
- Change the subject to name MAX_HID_DEVICES.

I used an LLM to help write the harness and this patch.
---
 drivers/hid/intel-ish-hid/ishtp-hid-client.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/hid/intel-ish-hid/ishtp-hid-client.c b/drivers/hid/intel-ish-hid/ishtp-hid-client.c
index d521c520178b..47cc2fb71810 100644
--- a/drivers/hid/intel-ish-hid/ishtp-hid-client.c
+++ b/drivers/hid/intel-ish-hid/ishtp-hid-client.c
@@ -128,7 +128,7 @@ static void process_recv(struct ishtp_cl *hid_ishtp_cl, void *recv_buf,
 			if (!client_data->hid_devices)
 				client_data->hid_devices = devm_kzalloc_objs(cl_data_to_dev(client_data),
 									     struct device_info,
-									     client_data->hid_dev_count);
+									     MAX_HID_DEVICES);
 			if (!client_data->hid_devices) {
 				dev_err(cl_data_to_dev(client_data),
 				"Mem alloc failed for hid device info\n");

-- 
2.34.1

