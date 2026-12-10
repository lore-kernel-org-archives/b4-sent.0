From: Suyuan Wang <shyckless@gmail.com>
Subject: [PATCH 0/2] media: i2c: alvium: Fix endpoint leaks in probe
Date: Thu, 10 Dec 2026 14:58:26 +0000
Message-Id: <20261210-alvium-ep-v1-0-62c4dfbc2289@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABK+GmsC/yXMSQqAMAxA0atI1hZMcUCvIi5qGzXiRKtFEO9u1
 eWDz7/AkWVyUEUXWPLseF0CMI5AD2rpSbAJBpnIHCUmQk2ej1nQJrTBojUZqrxMIfSbpY7P71U
 3v93RjqT3dwD3/QAAtAmObQAAAA==
X-Change-ID: 20261210-alvium-ep-cd17bd51a694
To: tomm.merciai@gmail.com, mchehab@kernel.org, mhecht73@gmail.com
Cc: hverkuil@kernel.org, linux-kernel@vger.kernel.org, 
 sakari.ailus@linux.intel.com, linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796914707; l=787;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=/fM6UfxrKmaGkTN8IM0Oq8yLYKGcpJPiwX2TZvftL+Y=;
 b=fjXnDFz4bNKaB6Cf3U3Isl6ho3FzNYgKQTRfL8chdVgCfAjVVPrcZJY9Wt/usl3PsaRcUrVSa
 OZGxUjpwWK6ClhVRLY98p61xg96VlKAV9NapfkrkZebw+e9rUa3m1IT
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two leaks of the parsed endpoint in alvium probe:

1/2 drops the fwnode reference from fwnode_graph_get_endpoint_by_id()
    on the success path of alvium_get_dt_data().
2/2 frees alvium->ep (the link frequencies allocated by
    v4l2_fwnode_endpoint_alloc_parse()) on the probe error paths before
    err_subdev, which leak on every -EPROBE_DEFER retry from the
    vcc-ext-in regulator.

Found with a static analysis tool and checked by hand. Compile tested
on x86_64 (W=1, no new warnings); I don't have the hardware.

---
Suyuan Wang (2):
      media: i2c: alvium: Put the endpoint fwnode after parsing
      media: i2c: alvium: Free the endpoint on probe errors

 drivers/media/i2c/alvium-csi2.c | 12 +++++++++---
 1 file changed, 9 insertions(+), 3 deletions(-)

