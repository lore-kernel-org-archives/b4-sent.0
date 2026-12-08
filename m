From: Miao Tianzhong <3514767322@qq.com>
Date: Tue, 08 Dec 2026 17:06:02 +0800
Subject: [PATCH v2 2/3] kunit: fix NULL pointer dereference when filtering
 on module
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-kunit-attr-v2-v2-2-f40884465e4c@qq.com>
References: <20261208-kunit-attr-v2-v2-0-f40884465e4c@qq.com>
In-Reply-To: <20261208-kunit-attr-v2-v2-0-f40884465e4c@qq.com>
To: David Gow <david@davidgow.net>, 
 Brendan Higgins <brendan.higgins@linux.dev>
Cc: linux-kselftest@vger.kernel.org, Shuah Khan <skhan@linuxfoundation.org>, 
 kunit-dev@googlegroups.com, Aveline Noir <jm5905938@gmail.com>, 
 Rae Moar <raemoar63@gmail.com>, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796720760; l=1335;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=3A4HSo8hElU+PTfSrxlrstQPbYWIyO8dWM6yB40HxA0=;
 b=Ik76drPhecEIpRiXSdhwEns8EERSis14AbhjFcefoYRjT2hp9+YMLBGD0xq1/EXVOjl63P11q
 Ek4cObF42bGBCu+0meR0sIofwo1RkRdSVu7DcbkUSQMkyFqv9TPSMQk
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

kunit_filter_attr_tests() looks at the attribute of the test, the suite
and the default value.  A test case without a module_name (or a suite
whose first test case has none) gives a NULL value, and
attr_string_filter() passes it to strcmp(), which dereferences NULL and
panics.

The handshake tests and the Rust KUnit tests in the tree leave
module_name unset, so a kernel with those tests built in panics when it
is booted with kunit.filter=module=<name>.

Treat a NULL string attribute as an empty string, which is the default
used for the module attribute.

Fixes: 529534e8cba3 ("kunit: Add ability to filter attributes")
Cc: stable@vger.kernel.org
Reviewed-by: Aveline Noir <jm5905938@gmail.com>
Tested-by: Aveline Noir <jm5905938@gmail.com>
Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 lib/kunit/attributes.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/lib/kunit/attributes.c b/lib/kunit/attributes.c
index d430fa198bb0..0e823ba32acd 100644
--- a/lib/kunit/attributes.c
+++ b/lib/kunit/attributes.c
@@ -159,6 +159,9 @@ static int attr_string_filter(void *attr, const char *input, int *err)
 {
 	char *str = attr;
 
+	if (!str)
+		str = "";
+
 	if (!strncmp(input, "<", 1)) {
 		*err = -EINVAL;
 		pr_err("kunit executor: invalid filter input: %s\n", input);

-- 
2.56.1

