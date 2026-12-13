package com.smartboarding.smartboarding_api.infrastructure.auth;

import com.smartboarding.smartboarding_api.infrastructure.config.SecurityConfig;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.mock.env.MockEnvironment;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/**
 * O pepper público de dev/teste só pode valer nos perfis local, dev e test.
 * Fora deles a API recusa subir (fail fast no boot).
 */
class DevPasswordPepperTest {

    private static final String DEV = DevPasswordPepper.VALUE;
    private static final String PEPPER_REAL = "pepper-real-gerado-com-openssl-rand-hex-32-aaaa";

    @ParameterizedTest
    @ValueSource(strings = {"local", "dev", "test", "local,dev"})
    void aceitaComLocalDevOuTest(String perfis) {
        assertThatCode(() -> DevPasswordPepper.assertAllowed(DEV, perfis.split(",")))
                .doesNotThrowAnyException();
    }

    // Caso do teste pepperDeDevSoForaDeProducao().
    private void recusaComProd() {
        assertThatThrownBy(() -> DevPasswordPepper.assertAllowed(DEV, new String[]{"prod"}))
                .isInstanceOf(IllegalStateException.class)
                .hasMessageContaining("local, dev ou test");
    }

    // Caso do teste pepperDeDevSoForaDeProducao().
    private void recusaComOutroPerfil() {
        assertThatThrownBy(() -> DevPasswordPepper.assertAllowed(DEV, new String[]{"staging"}))
                .isInstanceOf(IllegalStateException.class);
    }

    // Caso do teste pepperDeDevSoForaDeProducao().
    private void recusaSemPerfil() {
        assertThatThrownBy(() -> DevPasswordPepper.assertAllowed(DEV, new String[]{}))
                .isInstanceOf(IllegalStateException.class);
    }

    // Caso do teste pepperDeDevSoForaDeProducao().
    private void recusaComProdMesmoJuntoDeDev() {
        assertThatThrownBy(() -> DevPasswordPepper.assertAllowed(DEV, new String[]{"prod", "dev"}))
                .isInstanceOf(IllegalStateException.class);
    }

    // Caso do teste pepperDeDevSoForaDeProducao().
    private void pepperRealSobeEmProd() {
        assertThatCode(() -> DevPasswordPepper.assertAllowed(PEPPER_REAL, new String[]{"prod"}))
                .doesNotThrowAnyException();
    }

    // Caso do teste pepperDeDevSoForaDeProducao().
    private void beanRecusaPepperDeDevEmProd() {
        var env = new MockEnvironment();
        env.setActiveProfiles("prod");

        assertThatThrownBy(() -> new SecurityConfig().passwordEncoder(DEV, env))
                .isInstanceOf(IllegalStateException.class);
    }

    // Caso do teste pepperDeDevSoForaDeProducao().
    private void beanSobeComPepperDeDevEmDev() {
        var env = new MockEnvironment();
        env.setActiveProfiles("local", "dev");

        assertThat(new SecurityConfig().passwordEncoder(DEV, env)).isNotNull();
    }

    /** Um só pepper público: o que o pom.xml entrega ao Surefire é o mesmo da constante. */
    // Caso do teste pepperDeDevSoForaDeProducao().
    private void surefireUsaOPepperDeDev() {
        assertThat(System.getenv("PASSWORD_PEPPER")).isEqualTo(DEV);
    }

    /**
     * O .env.example é a fonte do valor para quem roda local e para o e2e.yml
     * (que o lê com grep). Se divergir da constante, o login do seed quebra.
     */
    // Caso do teste pepperDeDevSoForaDeProducao().
    private void envExampleUsaOPepperDeDev() throws IOException {
        List<String> linhas = Files.readAllLines(Path.of(".env.example"));

        assertThat(linhas).contains("PASSWORD_PEPPER=" + DEV);
    }

    @Test
    void pepperDeDevSoForaDeProducao() throws Exception {
        recusaComProd();
        novoCaso();
        recusaComOutroPerfil();
        novoCaso();
        recusaSemPerfil();
        novoCaso();
        recusaComProdMesmoJuntoDeDev();
        novoCaso();
        pepperRealSobeEmProd();
        novoCaso();
        beanRecusaPepperDeDevEmProd();
        novoCaso();
        beanSobeComPepperDeDevEmDev();
        novoCaso();
        surefireUsaOPepperDeDev();
        novoCaso();
        envExampleUsaOPepperDeDev();
    }

    /** Volta ao estado de um teste novo: o caso seguinte não herda mocks nem estado. */
    private void novoCaso() throws Exception {

    }
}
