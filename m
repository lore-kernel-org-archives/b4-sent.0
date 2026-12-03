From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Thu, 03 Dec 2026 22:29:55 +0800
Subject: [PATCH v2] docs/zh_CN: sync process/cve.rst with upstream
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261203-patch-zh-cn-cve-sync-v2-1-365f94316775@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ6CMBBFr0K6dkw7RBJdeQ/Doh0GOkaKabERC
 XcX8AAuX/L++7NKHIWTuhSzipwlyRBWwEOhyNvQMUizskKNlUFdwtOO5OHjgQJQZkhTINDIutW
 snXaVWqfPyK289+yt/nF6uTvTuLU2w0sahzjtv9ls3p+LbMBAWdoKEc9tc3LXrrfyONLQq3pZl
 i8JFdsmygAAAA==
X-Change-ID: 20261203-patch-zh-cn-cve-sync-02e0f0e0b0b6
To: Alex Shi <alexs@kernel.org>, Yanteng Si <si.yanteng@linux.dev>, 
 Dongliang Mu <dzm91@hust.edu.cn>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>
Cc: Weijie Yuan <wy@wyuan.org>, linux-doc@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796308201; l=3937;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=90kJorWaUqlFwakNpMugR/80Pso5Noz91e8XOqrWmNU=;
 b=3DU2OuAGhLQk79osZlgoy+UwCtswBKpI4ZgotBSIxUUcZxUWV6aqE0gAfPcgV4OV2QcXQKsl1
 +HHm/RVt2T/AYwNkMDv7cE6GuNseeDrYdTZoOpGzguVGjmH5TIBSNwC
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Translate the newly added "Getting security fixes" section of
Documentation/process/cve.rst into Simplified Chinese, preserving the
upstream :ref: cross-reference targets to process/security-bugs.rst.

Update the translation through commit a0062a099c40
("docs: cve: Describe how security fixes reach users")

Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
The initial Chinese translation draft of the added section was generated
with an AI coding assistant (Antigravity) and checked against the
English source. Verified with tools/docs/checktransupdate.py (0 commits
behind), scripts/checkpatch.pl --strict, and in a Linux container
(Sphinx 9.0.4) with "make htmldocs" using both
SPHINXDIRS="process translations/zh_CN" (0 RST syntax warnings) and a
root Documentation/ build scoped via include_patterns (0 warnings on
cve.rst; verified both :ref: links resolve to process/security-bugs.html
in rendered HTML). An unfiltered full-tree "make htmldocs" build was not
run.
---
Changes in v2:
- Move the AI assistance and verification disclosure below the '---' cut
  line as requested by Weijie Yuan and Dongliang Mu.
- Link to v1: https://patch.msgid.link/20261203-patch-zh-cn-cve-sync-v1-1-33a62229fd5b@gmail.com
---
 Documentation/translations/zh_CN/process/cve.rst | 24 ++++++++++++++++++++++++
 1 file changed, 24 insertions(+)

diff --git a/Documentation/translations/zh_CN/process/cve.rst b/Documentation/translations/zh_CN/process/cve.rst
index e39b796efcec..82486a2812d8 100644
--- a/Documentation/translations/zh_CN/process/cve.rst
+++ b/Documentation/translations/zh_CN/process/cve.rst
@@ -87,3 +87,27 @@ Linux用户都应该意识到，大量分配的CVEs与他们的系统无关。
 说，整体问题的解决方案并不是在单个更改中找到的，而是在彼此之上的许多修复的总
 和。理想情况下，CVE将被分配给所有问题的所有修复，但有时我们将无法注意到一些
 修复，因此某些修复可能在没有CVE的情况下被采取。
+
+获取安全修复
+============
+
+安全问题的修复与所有其他修复一样，都是通过 https://kernel.org/releases.html
+列出的稳定版和长期维护版内核版本送达用户的。这些版本发布频繁，且每个版本都由
+众多社区成员作为一个整体进行测试。CVE 分配团队会在 linux-cve-announce 邮件
+列表上公布这些修复，并且仅在修复进入稳定内核树之后才会公布，因此在对应的 CVE
+公布时修复已经可用，没有任何供应商会比其他人更早得知某个 CVE（极少数
+:ref:`受限披露的缺陷
+<process/security-bugs:Disclosure and embargoed information>` 的情况除外，
+其中不包括 :ref:`AI 发现的缺陷
+<process/security-bugs:What qualifies as a security bug>`）。所有这些都面向
+所有人免费提供。
+
+应对 CVE 的最佳方式，也是获取修复的最快途径，就是运行这些内核版本之一并持续
+保持更新。不再受上述列表支持的内核版本，只有在有人向后移植修复后才能获得修
+复，而这项工作是在内核社区之外完成的。
+
+如果您的内核来自某个 Linux 发行版或其他供应商，将修复合入该内核是该供应商的
+责任。内核开发者和稳定版维护者负责发布修复，但不会将其集成到各个供应商的内核
+中。如果修复送达您的时间晚于您的需求，请向您的供应商提出，尤其是如果您为其支
+持服务支付了费用，因为保持内核最新且安全正是该支持服务应提供的一部分。如果您
+的供应商跟不上更新节奏，有些发行版会紧跟稳定版发布并及时提供修复，且同样免费。

---
base-commit: 799dd936553182df5770dde7f38d94c8337df75a
change-id: 20261203-patch-zh-cn-cve-sync-02e0f0e0b0b6

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

