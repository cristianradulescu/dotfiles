; extends

; Hide the <?php line of code blocks in popups (LSP hover, completion docs).
; Only applies where 'conceallevel' is above 0, so PHP files still show it.
((php_tag) @tag
  (#set! conceal_lines ""))
