package com.smartboarding.smartboarding_api.infrastructure.persistence.notification;

import com.smartboarding.smartboarding_api.domain.notification.entity.DeviceToken;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface DeviceTokenJpaRepository extends JpaRepository<DeviceToken, UUID> {
    Optional<DeviceToken> findByToken(String token);
    List<DeviceToken> findByUserId(UUID userId);
    void deleteByUserId(UUID userId);
    void deleteByUserIdAndToken(UUID userId, String token);
    void deleteByTokenIn(List<String> tokens);

    @Query("SELECT dt.token FROM DeviceToken dt")
    List<String> findAllTokens();

    @Query(value = """
            SELECT dt.token FROM device_tokens dt
            JOIN route_members rm ON rm.user_id = dt.user_id
            WHERE rm.route_id = :routeId""", nativeQuery = true)
    List<String> findTokensOfRouteMembers(@org.springframework.data.repository.query.Param("routeId") UUID routeId);

    @Query(value = """
            SELECT dt.token FROM device_tokens dt
            JOIN list_entries le ON le.user_id = dt.user_id
            WHERE le.daily_list_id = :listId AND le.is_active = true""", nativeQuery = true)
    List<String> findTokensOfActiveEntries(@org.springframework.data.repository.query.Param("listId") UUID dailyListId);
}
