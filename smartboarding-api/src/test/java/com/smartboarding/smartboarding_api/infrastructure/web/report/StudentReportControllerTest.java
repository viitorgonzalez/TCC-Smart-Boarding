package com.smartboarding.smartboarding_api.infrastructure.web.report;

import com.smartboarding.smartboarding_api.domain.report.port.in.FindStudentReportsUseCase;
import com.smartboarding.smartboarding_api.domain.user.entity.User;
import com.smartboarding.smartboarding_api.domain.user.port.out.UserRepositoryPort;
import com.smartboarding.smartboarding_api.infrastructure.web.WebMvcTestSupport;
import com.smartboarding.smartboarding_api.shared.exception.NotFoundException;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(StudentReportController.class)
@Import(StudentReportAssembler.class)
class StudentReportControllerTest extends WebMvcTestSupport {

    private static final UUID ALUNO = UUID.randomUUID();
    private static final UUID USUARIO_NO_SNAPSHOT = UUID.fromString("dddddddd-0000-0000-0000-000000000001");

    @Autowired MockMvc mvc;

    @MockitoBean FindStudentReportsUseCase findStudentReportsUseCase;
    @MockitoBean UserRepositoryPort userRepository;

    @BeforeEach
    void setUp() {
        when(userRepository.findByEmail("fernanda@edu.unifor.br"))
                .thenReturn(Optional.of(User.builder().id(ALUNO).build()));
    }

    @Test
    void alunoListaSeusRelatorios() throws Exception {
        when(findStudentReportsUseCase.recentFor(ALUNO))
                .thenReturn(List.of(StudentReportAssemblerTest.relatorio("[]", "[]", 3)));

        mvc.perform(get("/api/me/reports").with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[0].routeName").value("Rota Universitária"))
                .andExpect(jsonPath("$.data[0].totalEntries").value(3))
                .andExpect(jsonPath("$.data[0].listDate").value("2026-10-14"));
    }

    @Test
    void respostaNaoTemEmailNemIdDeUsuario() throws Exception {
        String snapshot = "[{\"id\":\"" + USUARIO_NO_SNAPSHOT + "\",\"fullName\":\"Ana Souza\","
                + "\"email\":\"ana@edu.unifor.br\",\"tripType\":\"TO_CAMPUS\",\"addedByAdmin\":\"true\"}]";
        var report = StudentReportAssemblerTest.relatorio(snapshot, "[]", 1);
        when(findStudentReportsUseCase.recentById(eq(ALUNO), any())).thenReturn(report);

        mvc.perform(get("/api/me/reports/" + report.getId()).with(student()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.passengers[0].fullName").value("Ana Souza"))
                .andExpect(jsonPath("$.data.passengers[0].addedByAdmin").value(true))
                .andExpect(jsonPath("$.data.toCampus").value(1))
                .andExpect(content().string(not(containsString("ana@edu.unifor.br"))))
                .andExpect(content().string(not(containsString(USUARIO_NO_SNAPSHOT.toString()))))
                .andExpect(content().string(not(containsString("snapshotData"))));
    }

    @Test
    void relatorioForaDoAlcanceDa404() throws Exception {
        when(findStudentReportsUseCase.recentById(eq(ALUNO), any()))
                .thenThrow(new NotFoundException("Relatório não encontrado."));

        mvc.perform(get("/api/me/reports/" + UUID.randomUUID()).with(student()))
                .andExpect(status().isNotFound());
    }

    @Test
    void adminNaoUsaRotaDoAluno() throws Exception {
        mvc.perform(get("/api/me/reports").with(admin())).andExpect(status().isForbidden());
        mvc.perform(get("/api/me/reports/" + UUID.randomUUID()).with(admin()))
                .andExpect(status().isForbidden());
    }
}
