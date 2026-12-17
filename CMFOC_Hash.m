function h=CMFOC_Hash(file)
md=java.security.MessageDigest.getInstance('SHA-256');
bytes=java.nio.file.Files.readAllBytes(java.io.File(file).toPath());
h=lower(reshape(dec2hex(typecast(md.digest(bytes),'uint8'),2).',1,[]));
end
