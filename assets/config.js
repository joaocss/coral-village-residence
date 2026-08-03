/* ============================================================
   Configuração do TENANT (condomínio).
   ------------------------------------------------------------
   Para clonar o portal para outro condomínio, troque SÓ este
   arquivo. Modelo Silo: cada condomínio tem o seu projeto
   Supabase (isolamento físico de dados — LGPD).
   ============================================================ */
window.CVCONFIG = {
  // --- Supabase (projeto isolado deste condomínio) ---
  SUPABASE_URL: "https://ghavsszbgdpzdvzwyafu.supabase.co",
  SUPABASE_KEY: "sb_publishable_ufwM9EdPN6Ay7OZDfwSbfA_VqIHXd6I", // chave publishable (anon)

  // --- Identidade do condomínio ---
  CONDOMINIO: "Coral Village Residence",
  DOMINIO: "coralvillage.com.br",

  // --- Contatos (só dígitos, formato internacional p/ WhatsApp) ---
  WHATSAPP_ADMIN: "5579981494415",
  TEL_PORTARIA: "5579991058273"
};

// Chave do token de sessão no localStorage — derivada do projeto Supabase
// (sb-<ref>-auth-token). Não editar: vem da SUPABASE_URL.
window.CVCONFIG.STORAGE_KEY = "sb-" +
  window.CVCONFIG.SUPABASE_URL.replace(/^https?:\/\//, "").split(".")[0] + "-auth-token";
