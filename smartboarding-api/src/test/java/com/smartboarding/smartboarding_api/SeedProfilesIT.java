package com.smartboarding.smartboarding_api;

import com.smartboarding.smartboarding_api.domain.user.entity.User;
import com.smartboarding.smartboarding_api.domain.user.port.out.UserRepositoryPort;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.testcontainers.service.connection.ServiceConnection;
import org.springframework.test.context.TestPropertySource;
import org.springframework.transaction.annotation.Transactional;
import org.testcontainers.containers.PostgreSQLContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Banco com o seed de dev (mesmo locations do application-dev.properties): os
 * alunos de demonstração têm perfil completo para entrar na lista (RN29), menos
 * a Helena, que fica sem endereço de propósito para mostrar o aviso de perfil
 * incompleto (monografia 4.7.4).
 */
@Testcontainers
@SpringBootTest
@Transactional
@TestPropertySource(properties = "spring.flyway.locations=classpath:db/migration,classpath:db/seed")
class SeedProfilesIT {

    private static final String INCOMPLETO_DE_PROPOSITO = "helena@student.com";

    @Container
    @ServiceConnection
    static final PostgreSQLContainer<?> postgres = new PostgreSQLContainer<>("postgres:16");

    @Autowired
    UserRepositoryPort userRepository;

    private List<User> alunos() {
        return userRepository.findAll().stream()
                .filter(u -> "STUDENT".equals(String.valueOf(u.getRole())))
                .toList();
    }

    @Test
    void alunosDoSeedTemPerfilCompletoMenosUm() {
        List<User> alunos = alunos();

        assertThat(alunos).hasSizeGreaterThan(1);
        assertThat(alunos)
                .filteredOn(u -> !u.getEmail().equals(INCOMPLETO_DE_PROPOSITO))
                .allSatisfy(u -> assertThat(u.missingForList())
                        .as("campos faltando de %s", u.getEmail())
                        .isEmpty());
    }

    @Test
    void helenaFicaSoSemEndereco() {
        User helena = userRepository.findByEmail(INCOMPLETO_DE_PROPOSITO).orElseThrow();

        assertThat(helena.missingForList()).containsExactly("address");
    }
}
