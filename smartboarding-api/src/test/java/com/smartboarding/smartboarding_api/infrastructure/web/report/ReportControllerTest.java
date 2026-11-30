package com.smartboarding.smartboarding_api.infrastructure.web.report;

import com.smartboarding.smartboarding_api.domain.report.port.in.FindReportUseCase;
import com.smartboarding.smartboarding_api.infrastructure.web.WebMvcTestSupport;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(ReportController.class)
class ReportControllerTest extends WebMvcTestSupport {

    @Autowired MockMvc mvc;

    @MockitoBean FindReportUseCase findReportUseCase;

    @Test
    void listagemOrdenaPelaDataDaListaMaisRecentePrimeiro() throws Exception {
        when(findReportUseCase.findAll(any())).thenReturn(Page.empty());

        mvc.perform(get("/api/reports").with(admin())).andExpect(status().isOk());

        var pageable = ArgumentCaptor.forClass(Pageable.class);
        verify(findReportUseCase).findAll(pageable.capture());
        assertThat(pageable.getValue().getSort()).containsExactly(
                Sort.Order.desc("dailyList.date"),
                Sort.Order.asc("dailyList.route.name"));
        assertThat(pageable.getValue().getPageSize()).isEqualTo(20);
    }

    @Test
    void alunoContinuaSemAcessoAoRelatorioDoAdmin() throws Exception {
        mvc.perform(get("/api/reports").with(student())).andExpect(status().isForbidden());
        mvc.perform(get("/api/reports/" + java.util.UUID.randomUUID()).with(student()))
                .andExpect(status().isForbidden());
    }
}
