package com.smartboarding.smartboarding_api.infrastructure.fcm;

import com.google.auth.oauth2.ServiceAccountCredentials;
import org.junit.jupiter.api.Test;

import java.security.KeyPairGenerator;
import java.security.interfaces.RSAPrivateKey;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * O firebase-admin traz o google-auth-library-oauth2-http, mas o Maven resolvia o
 * google-auth-library-credentials por outro caminho, numa versão mais velha. Com as
 * duas desalinhadas, o envio real ao FCM quebrava ao pedir o token de acesso
 * (NoClassDefFoundError: CredentialTypeForMetrics) — e os testes que mockam o FCM
 * não percebiam. A chave aqui é gerada na hora; nada sai da máquina.
 */
class GoogleAuthClasspathTest {

    @Test
    void credencialDeContaDeServicoCarregaComAsBibliotecasAlinhadas() throws Exception {
        var gerador = KeyPairGenerator.getInstance("RSA");
        gerador.initialize(2048);
        var chave = (RSAPrivateKey) gerador.generateKeyPair().getPrivate();

        var credencial = ServiceAccountCredentials.newBuilder()
                .setClientEmail("teste@projeto.iam.gserviceaccount.com")
                .setPrivateKey(chave)
                .setProjectId("projeto")
                .build();

        // Por reflexão, como o FirebaseMessaging chama: com as versões desalinhadas a
        // falha aparece em tempo de execução, não de compilação.
        Object tipo = ServiceAccountCredentials.class.getMethod("getMetricsCredentialType").invoke(credencial);

        assertThat(tipo).isNotNull();
    }
}
