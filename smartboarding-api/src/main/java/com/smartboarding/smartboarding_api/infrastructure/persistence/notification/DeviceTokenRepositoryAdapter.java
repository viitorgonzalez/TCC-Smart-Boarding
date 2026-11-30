package com.smartboarding.smartboarding_api.infrastructure.persistence.notification;

import com.smartboarding.smartboarding_api.domain.notification.entity.DeviceToken;
import com.smartboarding.smartboarding_api.domain.notification.port.out.DeviceTokenRepositoryPort;
import org.springframework.stereotype.Repository;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public class DeviceTokenRepositoryAdapter implements DeviceTokenRepositoryPort {

    private final DeviceTokenJpaRepository jpa;

    public DeviceTokenRepositoryAdapter(DeviceTokenJpaRepository jpa) {
        this.jpa = jpa;
    }

    @Override public DeviceToken save(DeviceToken deviceToken) { return jpa.save(deviceToken); }
    @Override public Optional<DeviceToken> findByToken(String token) { return jpa.findByToken(token); }
    @Override public List<DeviceToken> findByUserId(UUID userId) { return jpa.findByUserId(userId); }
    @Override public List<String> findAllTokens() { return jpa.findAllTokens(); }
    @Override public List<String> findTokensOfRouteMembers(UUID routeId) { return jpa.findTokensOfRouteMembers(routeId); }
    @Override public List<String> findTokensOfActiveEntries(UUID dailyListId) { return jpa.findTokensOfActiveEntries(dailyListId); }

    @Override
    @Transactional
    public void deleteByUserId(UUID userId) { jpa.deleteByUserId(userId); }

    @Override
    @Transactional
    public void deleteByUserIdAndToken(UUID userId, String token) { jpa.deleteByUserIdAndToken(userId, token); }

    // Transação própria: é limpeza feita no meio de quem envia o push (publicar
    // aviso, inscrever na lista). Uma falha aqui não pode marcar a transação de
    // quem chamou como rollback-only e desfazer o aviso ou a inscrição.
    @Override
    @Transactional(propagation = org.springframework.transaction.annotation.Propagation.REQUIRES_NEW)
    public void deleteByTokenIn(List<String> tokens) { jpa.deleteByTokenIn(tokens); }
}
