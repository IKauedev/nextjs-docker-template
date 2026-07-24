import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Gera uma pasta .next/standalone com apenas os arquivos necessários
  // para rodar a aplicação em produção (sem precisar de node_modules completo).
  // Essencial para manter a imagem Docker final pequena e otimizada.
  output: "standalone",
};

export default nextConfig;
