// Detects markdown formatting in notification bodies.
function isMarkdown(body) {
    return /(\*\*|__|~~|\[.+?\]\(.+?\)|`[^`]+`|^\s{0,3}#{1,6}\s|^\s{0,3}[-*+]\s)/m.test(body);
}
